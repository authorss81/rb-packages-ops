test "from_rows builds a header-indexed table"
    import data_csv_table to C
    set table to C.from_rows([["name", "age", "active"], ["Ada", 36, yes], ["Bob", 40, no]], {source: "unit"})
    expect table.kind to be "data_csv_table.table"
    expect table.header to be ["name", "age", "active"]
    expect table.columns to be ["name", "age", "active"]
    expect table.headers to be table.header
    expect table.names to be table.header
    expect table.rows to be [["Ada", "36", "true"], ["Bob", "40", "false"]]
    expect table.data to be table.rows
    expect table.index.name to be 0
    expect table.index.age to be 1
    expect table.index.active to be 2
    expect C.headers(table) to be ["name", "age", "active"]
    expect C.columns(table) to be ["name", "age", "active"]
    expect C.column_names(table) to be ["name", "age", "active"]
    expect C.rows(table) to be table.rows
    expect C.row_count(table) to be 2
    expect C.column_count(table) to be 3
    expect C.has_column(table, "age") to be yes
    expect C.has_column(table, 2) to be yes
    expect C.has_column(table, 3) to be no
    expect C.has_column(table, "missing") to be no
    expect C.has_column(table, 0.5) to be no
    expect C.has_column(table, 1.5) to be no
    expect C.has_column(table, 1) to be yes
    expect table.options.source to be "unit"
    set selected to C.select_columns(table, ["name"])
    expect selected.options.source to be "unit"
    set filtered to C.filter_eq(table, "name", "Ada")
    expect filtered.options.source to be "unit"
    set contains_filtered to C.filter_contains(table, "name", "Ad")
    expect contains_filtered.options.source to be "unit"
    set changed to C.set_cell(table, 0, "age", 1)
    expect changed.options.source to be "unit"
end
test "from_rows handles empty tables, header-only tables, and generated headers"
    import data_csv_table to C
    set empty_table to C.from_rows([])
    expect empty_table.header to be []
    expect empty_table.rows to be []
    expect C.row_count(empty_table) to be 0
    expect C.column_count(empty_table) to be 0
    expect C.to_csv(empty_table) to be ""
    set header_only to C.from_rows([["a", "b"]])
    expect header_only.header to be ["a", "b"]
    expect header_only.rows to be []
    set generated to C.from_rows([["Ada", "36"], ["Bob", "40"]], {has_header: no})
    expect generated.header to be ["column_1", "column_2"]
    expect generated.rows to be [["Ada", "36"], ["Bob", "40"]]
    set explicit to C.from_rows([["Ada", "36"]], {has_header: no, header: ["name", "age"]})
    expect explicit.header to be ["name", "age"]
    expect explicit.rows to be [["Ada", "36"]]
    set overridden to C.from_rows([["ignored", "header"], ["Ada", "36"]], {header: ["name", "age"]})
    expect overridden.header to be ["name", "age"]
    expect overridden.rows to be [["ignored", "header"], ["Ada", "36"]]
end
test "from_rows validates rows, duplicate headers, widths, and ragged data"
    import data_csv_table to C
    set non_list_rejected to no
    try
        C.from_rows("not rows")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set non_list_rejected to yes
    end
    expect non_list_rejected to be yes
    set bad_row_rejected to no
    try
        C.from_rows([["a"], "not a row"])
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set bad_row_rejected to yes
    end
    expect bad_row_rejected to be yes
    set duplicate_rejected to no
    try
        C.from_rows([["a", "a"], ["1", "2"]])
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set duplicate_rejected to yes
    end
    expect duplicate_rejected to be yes
    set duplicate_table to C.from_rows([["a", "a"], ["1", "2"]], {allow_duplicate_headers: yes})
    expect duplicate_table.header to be ["a", "a"]
    expect C.select_col(duplicate_table, "a") to be ["1"]
    expect keys(duplicate_table.index) to be ["a"]
    set width_rejected to no
    try
        C.from_rows([["a", "b"], ["1"]], {strict_width: yes})
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set width_rejected to yes
    end
    expect width_rejected to be yes
    set ragged to C.from_rows([["a", "b"], ["1"], ["2", "3", "4"]])
    expect C.select_col(ragged, "a") to be ["1", "2"]
    expect C.select_col(ragged, "b") to be ["", "3"]
end
test "parse_csv reads RFC 4180 fields, quotes, empty cells, and CRLF"
    import data_csv_table to C
    set source to "name,note,empty\r\nAda,\"hello, world\",\r\nBob,\"say \"\"hi\"\"\",\"\"\r\n"
    set table to C.parse_csv(source)
    expect table.header to be ["name", "note", "empty"]
    expect table.rows to be [["Ada", "hello, world", ""], ["Bob", "say \"hi\"", ""]]
    expect C.select_col(table, "note") to be ["hello, world", "say \"hi\""]
    expect C.to_csv(table) to be "name,note,empty\r\nAda,\"hello, world\",\r\nBob,\"say \"\"hi\"\"\",\r\n"
end
test "parse_csv handles BOM, LF, CR, trailing newlines, and blank lines"
    import data_csv_table to C
    set bom to "﻿"
    set source to bom + "a,b\r\n1,2\r\n\r\n3,4\n5,6\r7,8\n"
    set rows to C.parse_rows(source)
    expect rows to be [["a", "b"], ["1", "2"], [""], ["3", "4"], ["5", "6"], ["7", "8"]]
    set skipped to C.parse_rows(source, {skip_empty_lines: yes})
    expect skipped to be [["a", "b"], ["1", "2"], ["3", "4"], ["5", "6"], ["7", "8"]]
    expect C.parse_rows("") to be []
    expect C.parse_rows(bom) to be []
    expect C.parse_rows("\n") to be [[""]]
    expect C.parse_rows("\n", {skip_empty_lines: yes}) to be []
    expect C.parse_rows("a,b\n") to be [["a", "b"]]
    expect C.parse_rows("a,b\n\n") to be [["a", "b"], [""]]
    expect C.parse_rows("a,b\r") to be [["a", "b"]]
    expect C.parse_rows(",,") to be [["", "", ""]]
    expect C.parse_rows("a,b,") to be [["a", "b", ""]]
end
test "parse_csv keeps embedded newlines and delimiters inside quotes"
    import data_csv_table to C
    set source to "id,body\r\n1,\"first\r\nsecond\"\r\n2,\"a,b,c\"\r\n3,\"one\ntwo\"\r\n"
    set table to C.parse_csv(source)
    expect table.rows[0][1] to be "first\r\nsecond"
    expect table.rows[1][1] to be "a,b,c"
    expect table.rows[2][1] to be "one\ntwo"
    set again to C.parse_csv(C.to_csv(table))
    expect again.rows to be table.rows
    expect C.to_csv(again) to be C.to_csv(table)
end
test "parse_csv supports custom delimiters, quotes, escapes, comments, and trimming"
    import data_csv_table to C
    set table to C.parse_csv("name;note\nAda;'a;b'\nBob;'it''s fine'\n", {delimiter: ";", quote: "'"})
    expect table.header to be ["name", "note"]
    expect table.rows to be [["Ada", "a;b"], ["Bob", "it's fine"]]
    expect C.to_csv(table, {delimiter: ";", quote: "'", line_ending: "lf"}) to be "name;note\nAda;'a;b'\nBob;'it''s fine'\n"
    set escaped to C.parse_csv("a,b\n1,\"x\\\"y\"\n", {escape: "\\"})
    expect escaped.rows to be [["1", "x\"y"]]
    set commented to C.parse_csv("# generated\nname,value\n# ignored\nAda, 36 \n", {comment: "#", trim_fields: yes})
    expect commented.header to be ["name", "value"]
    expect commented.rows to be [["Ada", "36"]]
    set aliased to C.parse_csv("a|b\n1|2\n", {separator: "|", quote_char: "'"})
    expect aliased.header to be ["a", "b"]
    expect aliased.rows to be [["1", "2"]]
end
test "parse_csv rejects malformed input and invalid options"
    import data_csv_table to C
    set bad_sources to ["a,\"unterminated", "a,\"x\"y", "a,b\"c", "a,\"x\\"]
    set all_rejected to yes
    for each bad_source in bad_sources
        set rejected to no
        try
            if bad_source is "a,\"x\\" then
                C.parse_csv(bad_source, {escape: "\\"})
            else
                C.parse_csv(bad_source)
            end
        catch error of Runtime failure
            expect contains(failure.message, "data_csv_table:") to be yes
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    set non_text_rejected to no
    try
        C.parse_csv(42)
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set non_text_rejected to yes
    end
    expect non_text_rejected to be yes
    set bad_options to [{delimiter: ""}, {delimiter: "ab"}, {delimiter: "\n"}, {quote: "ab"}, {escape: "ab"}, {line_ending: "sideways"}, {header: "not a list"}, {comment: "#", delimiter: "#"}, {comment: "#", quote: "#"}, {comment: "#", escape: "#"}, {comment: "\n"}, {comment: "x\ny"}, {comment: ",#"}, {comment: "\"#"}]
    set all_options_rejected to yes
    for each bad_option in bad_options
        set rejected to no
        try
            C.parse_csv("a,b\n1,2\n", bad_option)
        catch error of Runtime failure
            expect contains(failure.message, "data_csv_table:") to be yes
            set rejected to yes
        end
        if rejected is no then
            set all_options_rejected to no
        end
    end
    expect all_options_rejected to be yes
    set non_record_rejected to no
    try
        C.parse_csv("a,b\n", "not options")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set non_record_rejected to yes
    end
    expect non_record_rejected to be yes
    set filter_non_record_rejected to no
    try
        C.filter_eq(C.from_rows([["a"], ["1"]]), "a", "1", "not options")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set filter_non_record_rejected to yes
    end
    expect filter_non_record_rejected to be yes
    set contains_non_record_rejected to no
    try
        C.filter_contains(C.from_rows([["a"], ["1"]]), "a", "1", "not options")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set contains_non_record_rejected to yes
    end
    expect contains_non_record_rejected to be yes
end
test "select_col reads names, indexes, missing cells, and rejects bad columns"
    import data_csv_table to C
    set table to C.from_rows([["name", "age", "city"], ["Ada", "36", "London"], ["Bob"], ["Cy", "40", "Paris"]])
    expect C.select_col(table, "name") to be ["Ada", "Bob", "Cy"]
    expect C.select_col(table, 1) to be ["36", "", "40"]
    expect C.column_values(table, "city") to be ["London", "", "Paris"]
    expect C.select_col(C.from_rows([["a"]]), "a") to be []
    set missing_rejected to no
    try
        C.select_col(table, "missing")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set missing_rejected to yes
    end
    expect missing_rejected to be yes
    set range_rejected to no
    try
        C.select_col(table, 9)
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set range_rejected to yes
    end
    expect range_rejected to be yes
    set negative_rejected to no
    try
        C.select_col(table, -1)
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set negative_rejected to yes
    end
    expect negative_rejected to be yes
    set fractional_rejected to no
    try
        C.select_col(table, 1.5)
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set fractional_rejected to yes
    end
    expect fractional_rejected to be yes
end
test "filter_eq matches exact text and preserves table shape"
    import data_csv_table to C
    set table to C.from_rows([["name", "age", "city"], ["Ada", "36", "London"], ["Bob", "40", "Paris"], ["Ada", "36", "Paris"], ["Eve", "", "Paris"]])
    set paris to C.filter_eq(table, "city", "Paris")
    expect paris.header to be table.header
    expect paris.rows to be [["Bob", "40", "Paris"], ["Ada", "36", "Paris"], ["Eve", "", "Paris"]]
    expect C.filter_eq(table, "name", "Ada").rows to be [["Ada", "36", "London"], ["Ada", "36", "Paris"]]
    expect C.filter_eq(table, "name", nothing).rows to be []
    expect C.filter_eq(table, "age", "").rows to be [["Eve", "", "Paris"]]
    expect C.filter_eq(table, "name", "ada").rows to be []
    expect C.filter_eq(table, "name", "ada", {case_sensitive: no}).rows to be [["Ada", "36", "London"], ["Ada", "36", "Paris"]]
    expect C.filter_eq(table, "age", 36).rows to be [["Ada", "36", "London"], ["Ada", "36", "Paris"]]
    set missing_rejected to no
    try
        C.filter_eq(table, "missing", "x")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set missing_rejected to yes
    end
    expect missing_rejected to be yes
end
test "filter_contains supports substring matching and case folding"
    import data_csv_table to C
    set table to C.from_rows([["name", "city"], ["Ada", "London"], ["Bob", "Paris"], ["Ada", "Londonderry"]])
    expect C.filter_contains(table, "city", "London").rows to be [["Ada", "London"], ["Ada", "Londonderry"]]
    expect C.filter_contains(table, "city", "LONDON", {case_sensitive: no}).rows to be [["Ada", "London"], ["Ada", "Londonderry"]]
    expect C.filter_contains(table, "city", "Berlin").rows to be []
end
test "group_count counts first-seen groups and handles empty values"
    import data_csv_table to C
    set table to C.from_rows([["name", "city"], ["Ada", "London"], ["Bob", "Paris"], ["Ada", "Paris"], ["Eve", ""], ["Cy", ""]])
    set counts to C.group_count(table, "name")
    expect counts to be {Ada: 2, Bob: 1, Eve: 1, Cy: 1}
    expect keys(counts) to be ["Ada", "Bob", "Eve", "Cy"]
    set city_counts to C.group_count(table, "city")
    expect keys(city_counts) to be ["London", "Paris", ""]
    expect collections.field(city_counts, "London") to be 1
    expect collections.field(city_counts, "Paris") to be 2
    expect collections.field(city_counts, "") to be 2
    expect C.group_count(C.from_rows([["a"]]), "a") to be {}
    expect length(keys(C.group_count(C.from_rows([["a"]]), "a"))) to be 0
    expect C.group_counts(table, "city") to be [{value: "London", count: 1}, {value: "Paris", count: 2}, {value: "", count: 2}]
    expect C.value_counts(table, "city") to be C.group_counts(table, "city")
    set missing_rejected to no
    try
        C.group_count(table, "missing")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set missing_rejected to yes
    end
    expect missing_rejected to be yes
end
test "to_csv quotes special fields and round-trips unicode data"
    import data_csv_table to C
    set table to C.from_rows([["name", "note"], ["Ada", "a,b"], ["Bob", "say \"hi\""], ["Cy", "line1\r\nline2"], ["Dee", " padded "], ["Eve", "tab\there"], ["Fay", "café 😀"]])
    set rendered to C.to_csv(table)
    expect rendered to be "name,note\r\nAda,\"a,b\"\r\nBob,\"say \"\"hi\"\"\"\r\nCy,\"line1\r\nline2\"\r\nDee,\" padded \"\r\nEve,\"tab\there\"\r\nFay,café 😀\r\n"
    set again to C.parse_csv(rendered)
    expect again.header to be table.header
    expect again.rows to be table.rows
    expect C.to_csv(again) to be rendered
end
test "to_csv honors line endings, trailing newlines, headers, delimiters, and quoting options"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["1", "2"], ["3", "4"]])
    expect C.to_csv(table, {line_ending: "lf"}) to be "a,b\n1,2\n3,4\n"
    expect C.to_csv(table, {line_ending: "\n", trailing_newline: no}) to be "a,b\n1,2\n3,4"
    expect C.to_csv(table, {line_ending: "cr"}) to be "a,b\r1,2\r3,4\r"
    expect C.to_csv(table, {include_header: no}) to be "1,2\r\n3,4\r\n"
    expect C.to_csv(table, {delimiter: "\t", line_ending: "lf"}) to be "a\tb\n1\t2\n3\t4\n"
    expect C.to_csv(table, {quote_all: yes, line_ending: "lf"}) to be "\"a\",\"b\"\n\"1\",\"2\"\n\"3\",\"4\"\n"
    expect C.to_csv([["x", "y"], ["1", "2"]], {line_ending: "lf"}) to be "x,y\n1,2\n"
    expect C.stringify(table, {line_ending: "lf"}) to be C.to_csv(table, {line_ending: "lf"})
    expect C.serialize(table, {line_ending: "lf"}) to be C.to_csv(table, {line_ending: "lf"})
    expect C.format_csv(table, {line_ending: "lf"}) to be C.to_csv(table, {line_ending: "lf"})
end
test "to_csv rejects fields that require quoting when quoting is disabled"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["x,y", "z"]])
    set rejected to no
    try
        C.to_csv(table, {quote: nothing})
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
    set newline_rejected to no
    try
        C.to_csv(C.from_rows([["a"], ["x\ny"]]), {quote: ""})
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set newline_rejected to yes
    end
    expect newline_rejected to be yes
end
test "get_cell, set_cell, add_row, and add_column are immutable"
    import data_csv_table to C
    set base to C.from_rows([["name", "age"], ["Ada", "36"], ["Bob", "40"]])
    expect C.get_cell(base, 0, "name") to be "Ada"
    expect C.get_cell(base, 1, 1) to be "40"
    set changed to C.set_cell(base, 0, "age", 37)
    expect C.get_cell(changed, 0, "age") to be "37"
    expect C.get_cell(base, 0, "age") to be "36"
    set padded to C.set_cell(C.from_rows([["a", "b", "c"], ["1"]]), 0, 2, "3")
    expect padded.rows to be [["1", "", "3"]]
    set appended to C.add_row(base, ["Cy", 42])
    expect C.row_count(appended) to be 3
    expect appended.rows[2] to be ["Cy", "42"]
    expect C.row_count(base) to be 2
    set wider to C.add_column(base, "city", ["London"], "Unknown")
    expect wider.header to be ["name", "age", "city"]
    expect wider.rows to be [["Ada", "36", "London"], ["Bob", "40", "Unknown"]]
    set out_of_range_rejected to no
    try
        C.get_cell(base, 9, "name")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set out_of_range_rejected to yes
    end
    expect out_of_range_rejected to be yes
    set duplicate_column_rejected to no
    try
        C.add_column(base, "name", ["x", "y"], "")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set duplicate_column_rejected to yes
    end
    expect duplicate_column_rejected to be yes
    set duplicate_base to C.from_rows([["a"], ["1"]], {allow_duplicate_headers: yes})
    set duplicate_added to C.add_column(duplicate_base, "a", ["2"], "")
    expect duplicate_added.header to be ["a", "a"]
    expect duplicate_added.index.a to be 0
    expect C.select_col(duplicate_added, "a") to be ["1"]
    set extra_values_rejected to no
    try
        C.add_column(C.from_rows([["a"], ["1"]]), "b", [1, 2, 3], "")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set extra_values_rejected to yes
    end
    expect extra_values_rejected to be yes
end
test "to_records and from_records round-trip record-shaped data"
    import data_csv_table to C
    set table to C.from_rows([["name", "age"], ["Ada", "36"], ["Bob", "40"]])
    set records to C.to_records(table)
    expect records[0].name to be "Ada"
    expect records[0].age to be "36"
    expect records[1].name to be "Bob"
    set rebuilt to C.from_records(records)
    expect rebuilt.header to be ["name", "age"]
    expect rebuilt.rows to be table.rows
    set sparse to C.from_records([{name: "Ada"}, {name: "Bob", age: 40}], {allow_lossy_projection: yes})
    expect sparse.header to be ["name", "age"]
    expect sparse.rows to be [["Ada", ""], ["Bob", "40"]]
    set empty_records to C.from_records([])
    expect empty_records.header to be []
    expect empty_records.rows to be []
    set empty_headered to C.from_records([], {header: ["a", "b"]})
    expect empty_headered.header to be ["a", "b"]
    expect empty_headered.rows to be []
    expect C.to_csv(empty_headered, {line_ending: "lf"}) to be "a,b\n"
    set duplicate_rejected to no
    try
        C.to_records(C.from_rows([["a", "a"], ["1", "2"]], {allow_duplicate_headers: yes}))
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set duplicate_rejected to yes
    end
    expect duplicate_rejected to be yes
    set from_duplicate_rejected to no
    try
        C.from_records([{a: "1", b: "2"}], {header: ["a", "a"]})
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set from_duplicate_rejected to yes
    end
    expect from_duplicate_rejected to be yes
    set from_duplicate_allowed to C.from_records([{a: "1", b: "2"}], {header: ["a", "a"], allow_duplicate_headers: yes, allow_lossy_projection: yes})
    expect from_duplicate_allowed.header to be ["a", "a"]
    expect from_duplicate_allowed.index.a to be 0
    expect from_duplicate_allowed.rows to be [["1", "1"]]
end
test "select_columns keeps requested order and rejects unknown columns"
    import data_csv_table to C
    set table to C.from_rows([["name", "age", "city"], ["Ada", "36", "London"], ["Bob", "40", "Paris"]])
    set subset to C.select_columns(table, ["city", "name"])
    expect subset.header to be ["city", "name"]
    expect subset.rows to be [["London", "Ada"], ["Paris", "Bob"]]
    set rejected to no
    try
        C.select_columns(table, ["name", "missing"])
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set rejected to yes
    end
    expect rejected to be yes
end
test "helpers tolerate raw row lists where a table is expected"
    import data_csv_table to C
    set raw to [["name", "age"], ["Ada", "36"], ["Bob", "40"]]
    expect C.headers(raw) to be ["name", "age"]
    expect C.rows(raw) to be [["Ada", "36"], ["Bob", "40"]]
    expect C.select_col(raw, "name") to be ["Ada", "Bob"]
    expect C.filter_eq(raw, "age", "40").rows to be [["Bob", "40"]]
    set raw_counts to C.group_count(raw, "age")
    expect keys(raw_counts) to be ["36", "40"]
    expect collections.field(raw_counts, "36") to be 1
    expect collections.field(raw_counts, "40") to be 1
    set reject to no
    try
        C.row_count("not a table")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set reject to yes
    end
    expect reject to be yes
end
test "parse_csv produces tables ready for filtering and grouping"
    import data_csv_table to C
    set source to "region,product,units\r\nNorth,Widget,10\r\nSouth,Widget,5\r\nNorth,Gadget,7\r\nSouth,Widget,3\r\nEast,Gadget,1\r\n"
    set table to C.parse_csv(source)
    expect C.group_count(table, "region") to be {North: 2, South: 2, East: 1}
    expect C.group_count(table, "product") to be {Widget: 3, Gadget: 2}
    expect C.select_col(C.filter_eq(table, "product", "Widget"), "units") to be ["10", "5", "3"]
    expect C.to_csv(C.filter_eq(table, "region", "North"), {line_ending: "lf"}) to be "region,product,units\nNorth,Widget,10\nNorth,Gadget,7\n"
end
test "parse_csv handles malformed-looking but valid quoted content"
    import data_csv_table to C
    set source to "a,b,c\r\n\"\"\"quoted\"\"\",\",\",\"line\r\nbreak\"\r\n,\" \",\"\t\"\r\n"
    set rows to C.parse_rows(source)
    expect rows[0] to be ["a", "b", "c"]
    expect rows[1] to be ["\"quoted\"", ",", "line\r\nbreak"]
    expect rows[2] to be ["", " ", "\t"]
    set table to C.from_rows(rows)
    expect C.to_csv(table, {neutralize_formulas: no}) to be source
end
test "parser and writer handle large deterministic tables"
    import data_csv_table to C
    set source_lines to ["id,group,note,value"]
    set group_names to ["alpha", "beta", "gamma", "delta"]
    set index to 0
    while index < 400
        set group to group_names[index % 4]
        set note to "row " + to_text(index)
        if index % 37 is 0 then
            set note to note + ", \"quoted\""
        end
        if index % 53 is 0 then
            set note to note + "\r\ncontinued"
        end
        set source_lines to push(source_lines, to_text(index) + "," + group + ",\"" + text.replace(note, "\"", "\"\"") + "\"," + to_text(index * 7))
        set index to index + 1
    end
    set source to text.join(source_lines, "\r\n") + "\r\n"
    set table to C.parse_csv(source)
    expect C.row_count(table) to be 400
    expect C.column_count(table) to be 4
    expect length(C.select_col(table, "id")) to be 400
    expect C.group_count(table, "group") to be {alpha: 100, beta: 100, gamma: 100, delta: 100}
    expect C.select_col(table, "id")[0] to be "0"
    expect C.select_col(table, "id")[399] to be "399"
    set rendered to C.to_csv(table)
    set again to C.parse_csv(rendered)
    expect again.rows to be table.rows
    expect C.to_csv(again) to be rendered
end
test "parser handles a very large quoted field without truncation"
    import data_csv_table to C
    set pieces to []
    set index to 0
    while index < 5000
        set pieces to push(pieces, "x")
        set index to index + 1
    end
    set big to text.join(pieces, "")
    set table to C.parse_csv("id,payload\r\n1,\"" + big + "\"\r\n")
    expect length(table.rows[0][1]) to be 5000
    expect table.rows[0][1] to be big
    expect C.to_csv(table, {line_ending: "lf"}) to be "id,payload\n1," + big + "\n"
end
test "parse_csv handles comment-only input, comments at EOF, and disabled quoting"
    import data_csv_table to C
    expect C.parse_rows("# one\n# two\n", {comment: "#"}) to be []
    expect C.parse_rows("# one", {comment: "#"}) to be []
    expect C.parse_rows("a,b\n# ignored\n1,2\n", {comment: "#"}) to be [["a", "b"], ["1", "2"]]
    set literal to C.parse_csv("a,b\n\"x\",y\n", {quote: nothing})
    expect literal.rows to be [["\"x\"", "y"]]
    expect C.to_csv(literal, {quote: nothing, line_ending: "lf"}) to be "a,b\n\"x\",y\n"
end
test "comment-like and BOM-like fields are quoted and round-trip"
    import data_csv_table to C
    set opts to {comment: "#", line_ending: "lf"}
    set table to C.from_rows([["#id", "note"], ["#tag", "x"], ["id", "#other"]])
    set rendered to C.to_csv(table, opts)
    set again to C.parse_csv(rendered, opts)
    expect again.header to be ["#id", "note"]
    expect again.rows to be [["#tag", "x"], ["id", "#other"]]
    expect C.to_csv(again, opts) to be rendered
    set bom to "﻿"
    set bom_table to C.from_rows([["id", "note"], [bom + "keep", "x"]])
    set bom_rendered to C.to_csv(bom_table, {line_ending: "lf"})
    set bom_again to C.parse_csv(bom_rendered)
    expect bom_again.rows to be [[bom + "keep", "x"]]
    expect C.to_csv(bom_again, {line_ending: "lf"}) to be bom_rendered
end
test "comment markers beginning with the quote or delimiter are rejected"
    import data_csv_table to C
    set bad_options to [{comment: ",#"}, {comment: "\"#"}, {comment_prefix: ",#"}, {comment_prefix: "\"#"}]
    set all_rejected to yes
    for each bad_option in bad_options
        set parse_rejected to no
        try
            C.parse_csv("\"#x,y\",z\n", bad_option)
        catch error of Runtime failure
            expect contains(failure.message, "data_csv_table:") to be yes
            set parse_rejected to yes
        end
        if parse_rejected is no then
            set all_rejected to no
        end
        set write_rejected to no
        try
            C.to_csv(C.from_rows([["#x,y", "z"]]), bad_option)
        catch error of Runtime failure
            expect contains(failure.message, "data_csv_table:") to be yes
            set write_rejected to yes
        end
        if write_rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    set valid to C.from_rows([["a", "b"], ["c", "d"]])
    set slash_comma to {comment: "/,", line_ending: "lf"}
    expect C.parse_csv(C.to_csv(valid, slash_comma), slash_comma).rows to be valid.rows
    set slash_quote to {comment: "/\"", line_ending: "lf"}
    expect C.parse_csv(C.to_csv(valid, slash_quote), slash_quote).rows to be valid.rows
end
test "comment markers cannot be formed across field boundaries on output"
    import data_csv_table to C
    set boundary_opts to {comment: "/,", line_ending: "lf"}
    set boundary_table to C.from_rows([["/", "name"], ["/", "x"]])
    set boundary_rendered to C.to_csv(boundary_table, boundary_opts)
    expect boundary_rendered to be "\"/\",name\n\"/\",x\n"
    set boundary_again to C.parse_csv(boundary_rendered, boundary_opts)
    expect boundary_again.header to be ["/", "name"]
    expect boundary_again.rows to be [["/", "x"]]
    set cross_opts to {comment: "a,bc", line_ending: "lf"}
    set cross_table to C.from_rows([["h1", "h2", "h3"], ["a", "bc", "d"]])
    set cross_rendered to C.to_csv(cross_table, cross_opts)
    expect cross_rendered to be "h1,h2,h3\n\"a\",bc,d\n"
    set cross_again to C.parse_csv(cross_rendered, cross_opts)
    expect cross_again.header to be ["h1", "h2", "h3"]
    expect cross_again.rows to be [["a", "bc", "d"]]
    set no_quote_rejected to no
    try
        C.to_csv(boundary_table, {comment: "/,", quote: nothing})
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set no_quote_rejected to yes
    end
    expect no_quote_rejected to be yes
end
test "parse_csv supports lenient recovery and optional space after a closing quote"
    import data_csv_table to C
    set lenient to C.parse_csv("a,b\"c\n", {strict: no})
    expect lenient.header to be ["a", "b\"c"]
    set spaced to C.parse_csv("a,b\n\"x\" ,y\n", {allow_space_after_quote: yes})
    expect spaced.rows to be [["x", "y"]]
    set strict_rejected to no
    try
        C.parse_csv("a,b\n\"x\" ,y\n")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set strict_rejected to yes
    end
    expect strict_rejected to be yes
end
test "escaped quoted fields round-trip through the writer"
    import data_csv_table to C
    set table to C.from_rows([["id", "note"], ["1", "x\"y\\z"]])
    set rendered to C.to_csv(table, {escape: "\\", line_ending: "lf"})
    expect rendered to be "id,note\n1,\"x\\\"y\\\\z\"\n"
    set again to C.parse_csv(rendered, {escape: "\\"})
    expect again.rows to be table.rows
end
test "from_records honors explicit header order and from_rows uses the widest row"
    import data_csv_table to C
    set table to C.from_records([{name: "Ada", age: 36, city: "London"}], {header: ["city", "name"], allow_lossy_projection: yes})
    expect table.header to be ["city", "name"]
    expect table.rows to be [["London", "Ada"]]
    set generated to C.from_rows([["Ada"], ["Bob", "40", "Paris"]], {has_header: no})
    expect generated.header to be ["column_1", "column_2", "column_3"]
    expect generated.rows to be [["Ada"], ["Bob", "40", "Paris"]]
end
test "header-only and empty tables serialize consistently"
    import data_csv_table to C
    set header_only to C.from_rows([["a", "b"]])
    expect C.to_csv(header_only, {line_ending: "lf"}) to be "a,b\n"
    expect C.to_csv(header_only, {include_header: no}) to be ""
    set empty_table to C.from_rows([])
    expect C.to_csv(empty_table, {line_ending: "lf", include_header: yes}) to be ""
end
test "immutable mutations reject invalid tables, indexes, and widths"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["1", "2"]], {strict_width: yes})
    set width_rejected to no
    try
        C.add_row(table, ["3"])
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set width_rejected to yes
    end
    expect width_rejected to be yes
    set non_table_rejected to no
    try
        C.set_cell([["a"], ["1"]], 0, "a", "x")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set non_table_rejected to yes
    end
    expect non_table_rejected to be yes
    set fractional_rejected to no
    try
        C.get_cell(table, 0.5, "a")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set fractional_rejected to yes
    end
    expect fractional_rejected to be yes
    set negative_rejected to no
    try
        C.get_cell(table, -1, "a")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set negative_rejected to yes
    end
    expect negative_rejected to be yes
end
test "duplicate headers and ragged selections use the first matching column"
    import data_csv_table to C
    set table to C.from_rows([["a", "b", "a"], ["1", "2", "3"]], {allow_duplicate_headers: yes})
    expect C.select_col(table, "a") to be ["1"]
    expect C.filter_eq(table, "a", "1").rows to be [["1", "2", "3"]]
    set duplicate_counts to C.group_count(table, "a")
    expect keys(duplicate_counts) to be ["1"]
    expect collections.field(duplicate_counts, "1") to be 1
    expect C.select_col(table, 2) to be ["3"]
    expect C.select_columns(table, ["a", "b"]).rows to be [["1", "2"]]
end
test "add_column pads short ragged rows and preserves wide-row extras"
    import data_csv_table to C
    set short_table to C.from_rows([["a", "b", "c"], ["1"]])
    set short_added to C.add_column(short_table, "d", ["x"], "F")
    expect short_added.header to be ["a", "b", "c", "d"]
    expect short_added.rows to be [["1", "", "", "x"]]
    expect C.select_col(short_added, "d") to be ["x"]
    expect C.select_col(short_added, "b") to be [""]
    set wide_table to C.from_rows([["a", "b"], ["1", "2", "extra"]])
    set wide_added to C.add_column(wide_table, "c", ["x"], "F")
    expect wide_added.header to be ["a", "b", "c"]
    expect wide_added.rows to be [["1", "2", "x", "extra"]]
    expect C.select_col(wide_added, "c") to be ["x"]
    expect C.select_col(wide_added, "b") to be ["2"]
end
test "add_column uses supplied values and the fill for remaining rows"
    import data_csv_table to C
    set table to C.from_rows([["a"], ["1"], ["2"], ["3"]])
    set added to C.add_column(table, "b", ["x"], "fallback")
    expect added.rows to be [["1", "x"], ["2", "fallback"], ["3", "fallback"]]
    set blank_fill to C.add_column(table, "b", [], nothing)
    expect blank_fill.rows to be [["1", ""], ["2", ""], ["3", ""]]
    set ragged to C.from_rows([["a", "b"], ["1"], ["2", "3", "extra"]])
    set mixed to C.add_column(ragged, "c", ["x"], "F")
    expect mixed.header to be ["a", "b", "c"]
    expect mixed.rows to be [["1", "", "x"], ["2", "3", "F", "extra"]]
    expect C.select_col(mixed, "c") to be ["x", "F"]
end
test "to_csv normalizes documented option aliases on existing tables"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["1", "2"]])
    expect C.to_csv(table, {separator: "|", newline: "lf"}) to be "a|b\n1|2\n"
    expect C.to_csv(table, {quote_char: "'", quote_all: yes, newline: "lf"}) to be "'a','b'\n'1','2'\n"
    set escaped to C.from_rows([["a", "b"], ["x\"y", "z"]])
    expect C.to_csv(escaped, {escape_char: "\\", newline: "lf"}) to be "a,b\n\"x\\\"y\",z\n"
    set comment_table to C.from_rows([["#id", "note"], ["#tag", "x"], ["id", "#other"]])
    set opts to {comment_prefix: "#", line_ending: "lf"}
    set rendered to C.to_csv(comment_table, opts)
    set again to C.parse_csv(rendered, opts)
    expect again.header to be ["#id", "note"]
    expect again.rows to be [["#tag", "x"], ["id", "#other"]]
    expect C.stringify(comment_table, opts) to be C.to_csv(comment_table, opts)
    expect C.serialize(comment_table, opts) to be C.to_csv(comment_table, opts)
    expect C.format_csv(comment_table, opts) to be C.to_csv(comment_table, opts)
    expect C.to_csv(table, {trim: yes, newline: "lf"}) to be "a,b\n1,2\n"
    to rejects_option_conflict(action)
        try
            action()
        catch error of Runtime failure
            expect contains(failure.message, "data_csv_table:") to be yes
            expect contains(failure.message, "conflicting options") to be yes
            give back yes
        end
        give back no
    end
    expect rejects_option_conflict(to ()
        C.to_csv(table, {newline: "lf", line_ending: "cr"})
    end) to be yes
    expect rejects_option_conflict(to ()
        C.to_csv(table, {separator: "|", delimiter: ";", newline: "lf"})
    end) to be yes
    expect C.to_csv(table, {newline: "lf", line_ending: "\n"}) to be "a,b\n1,2\n"
end
test "to_csv rejects invalid alias option overrides"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["1", "2"]])
    set bad_options to [{separator: ""}, {separator: "ab"}, {quote_char: "ab"}, {escape_char: "ab"}, {comment_prefix: "\n"}, {newline: "sideways"}, {comment_prefix: ",#"}, {comment_prefix: "\"#"}]
    set all_rejected to yes
    for each bad_option in bad_options
        set rejected to no
        try
            C.to_csv(table, bad_option)
        catch error of Runtime failure
            expect contains(failure.message, "data_csv_table:") to be yes
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
end
test "to_csv and its aliases reject non-record options"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["1", "2"]])
    set raw to [["a", "b"], ["1", "2"]]
    set table_rejected to no
    try
        C.to_csv(table, "not options")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set table_rejected to yes
    end
    expect table_rejected to be yes
    set raw_rejected to no
    try
        C.to_csv(raw, 42)
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set raw_rejected to yes
    end
    expect raw_rejected to be yes
    set stringify_rejected to no
    try
        C.stringify(table, "not options")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set stringify_rejected to yes
    end
    expect stringify_rejected to be yes
    set serialize_rejected to no
    try
        C.serialize(raw, [1, 2])
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set serialize_rejected to yes
    end
    expect serialize_rejected to be yes
    set format_rejected to no
    try
        C.format_csv(table, 42)
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set format_rejected to yes
    end
    expect format_rejected to be yes
end
test "parse_csv honors generated and explicit headers with strict widths"
    import data_csv_table to C
    set generated to C.parse_csv("1,2\n3,4\n", {has_header: no})
    expect generated.header to be ["column_1", "column_2"]
    expect generated.rows to be [["1", "2"], ["3", "4"]]
    expect C.to_csv(generated, {line_ending: "lf"}) to be "1,2\n3,4\n"
    set explicit to C.parse_csv("1,2\n3,4\n", {header: ["x", "y"]})
    expect explicit.header to be ["x", "y"]
    expect explicit.rows to be [["1", "2"], ["3", "4"]]
    set explicit_no_header to C.parse_csv("1,2\n3,4\n", {has_header: no, header: ["x", "y"]})
    expect explicit_no_header.header to be ["x", "y"]
    expect explicit_no_header.rows to be [["1", "2"], ["3", "4"]]
    expect C.to_csv(explicit_no_header, {line_ending: "lf"}) to be "1,2\n3,4\n"
    set strict_ok to C.parse_csv("a,b\n1,2\n3,4\n", {strict_width: yes})
    expect strict_ok.rows to be [["1", "2"], ["3", "4"]]
    set strict_bad to no
    try
        C.parse_csv("a,b\n1\n2,3,4\n", {strict_width: yes})
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set strict_bad to yes
    end
    expect strict_bad to be yes
end
test "parse_rows trims fields and skips blank records in order"
    import data_csv_table to C
    expect C.parse_rows("a, b\n 1 , 2 \n", {trim_fields: yes}) to be [["a", "b"], ["1", "2"]]
    expect C.parse_rows("a,b\n   \n1,2\n", {skip_empty_lines: yes}) to be [["a", "b"], ["   "], ["1", "2"]]
    expect C.parse_rows("a,b\n   \n1,2\n", {skip_empty_lines: yes, trim_fields: yes}) to be [["a", "b"], ["1", "2"]]
    expect C.parse_rows(",\n", {skip_empty_lines: yes}) to be [["", ""]]
    expect C.parse_rows("\n\n", {skip_empty_lines: yes}) to be []
    expect C.parse_rows("\"\"\n", {skip_empty_lines: yes}) to be [[""]]
    expect C.parse_rows("a,b\r\n\r\n1,2\r\n", {skip_empty_lines: yes}) to be [["a", "b"], ["1", "2"]]
end
test "comment handling supports multi-character markers, CRLF, EOF, and mid-line text"
    import data_csv_table to C
    expect C.parse_rows("// one\n// \"two\",x\na,b\n1,2\n", {comment: "//"}) to be [["a", "b"], ["1", "2"]]
    expect C.parse_rows("a,b\nx,#y\n", {comment: "#"}) to be [["a", "b"], ["x", "#y"]]
    expect C.parse_rows("# only", {comment: "#"}) to be []
    expect C.parse_rows("a,b\r#c\r1,2", {comment: "#"}) to be [["a", "b"], ["1", "2"]]
    expect C.parse_rows("﻿#c\r\na,b\r\n", {comment: "#"}) to be [["a", "b"]]
    expect C.parse_rows("// one\r\na,b\r\n", {comment: "//", skip_empty_lines: yes}) to be [["a", "b"]]
end
test "BOM is stripped only at the start and preserved as quoted data elsewhere"
    import data_csv_table to C
    set bom to "﻿"
    expect C.parse_rows(bom) to be []
    set table to C.parse_csv(bom + "id,note\n1,x\n")
    expect table.header to be ["id", "note"]
    set header_bom to C.from_rows([[bom + "id", "note"], ["1", "x"]])
    set rendered to C.to_csv(header_bom, {line_ending: "lf"})
    expect starts_with(rendered, "\"") to be yes
    set again to C.parse_csv(rendered)
    expect again.header to be [bom + "id", "note"]
    expect again.rows to be [["1", "x"]]
    set middle to C.from_rows([["id", "note"], ["a" + bom + "b", "x"]])
    set middle_rendered to C.to_csv(middle, {line_ending: "lf"})
    expect C.parse_csv(middle_rendered).rows to be [["a" + bom + "b", "x"]]
end
test "parser handles empty fields, delimiter-only rows, and zero-column tables"
    import data_csv_table to C
    expect C.parse_rows(",") to be [["", ""]]
    expect C.parse_rows(",,") to be [["", "", ""]]
    expect C.parse_rows("a,b,") to be [["a", "b", ""]]
    expect C.parse_rows(",\n") to be [["", ""]]
    set blank_columns to C.from_rows([[], []])
    expect blank_columns.header to be []
    expect blank_columns.rows to be [[]]
    set zero_width_rejected to no
    try
        C.to_csv(blank_columns, {line_ending: "lf"})
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set zero_width_rejected to yes
    end
    expect zero_width_rejected to be yes
    expect C.to_csv(blank_columns, {line_ending: "lf", zero_width_rows: yes}) to be "\"\"\n"
    set quoted_empty to C.parse_csv("\"\"\n")
    expect quoted_empty.header to be []
    expect quoted_empty.rows to be [[]]
    expect quoted_empty.options.zero_width_rows to be yes
    expect C.to_csv(quoted_empty, {line_ending: "lf"}) to be "\"\"\n"
    set quoted_empty_multi to C.parse_csv("\"\"\n\"\"\n")
    expect quoted_empty_multi.header to be []
    expect quoted_empty_multi.rows to be [[], []]
    expect quoted_empty_multi.options.zero_width_rows to be yes
    expect C.to_csv(quoted_empty_multi, {line_ending: "lf"}) to be "\"\"\n\"\"\n"
    expect C.parse_rows("\"\"\n") to be [[""]]
    set empty_name to C.from_rows([[""], [""]])
    expect empty_name.header to be [""]
    expect C.to_csv(empty_name, {line_ending: "lf"}) to be "\n\n"
end
test "custom delimiters include whitespace and multibyte characters"
    import data_csv_table to C
    set spaced to C.parse_csv("a b\n1 2\n", {delimiter: " "})
    expect spaced.header to be ["a", "b"]
    expect spaced.rows to be [["1", "2"]]
    set quoted_space to C.from_rows([["a", "b"], ["x y", "z"]])
    set rendered to C.to_csv(quoted_space, {delimiter: " ", line_ending: "lf"})
    expect rendered to be "a b\n\"x y\" z\n"
    expect C.parse_csv(rendered, {delimiter: " "}).rows to be quoted_space.rows
    set section to C.parse_csv("a§b\n1§2\n", {delimiter: "§"})
    expect section.rows to be [["1", "2"]]
    set tabbed to C.from_rows([["a", "b"], ["x\ty", "z"]])
    set tab_rendered to C.to_csv(tabbed, {delimiter: "\t", line_ending: "lf"})
    expect C.parse_csv(tab_rendered, {delimiter: "\t"}).rows to be tabbed.rows
end
test "writer honors line ending aliases case-insensitively"
    import data_csv_table to C
    set table to C.from_rows([["a"], ["1"]])
    expect C.to_csv(table, {line_ending: "CRLF"}) to be "a\r\n1\r\n"
    expect C.to_csv(table, {line_ending: "Lf"}) to be "a\n1\n"
    expect C.to_csv(table, {line_ending: "UNIX"}) to be "a\n1\n"
    expect C.to_csv(table, {line_ending: "OldMac"}) to be "a\r1\r"
    expect C.to_csv(table, {newline: "windows"}) to be "a\r\n1\r\n"
end
test "writer escape handling round-trips quotes, escapes, and combined values"
    import data_csv_table to C
    set backslash to C.from_rows([["a", "b"], ["x\\y", "z"]])
    set backslash_rendered to C.to_csv(backslash, {escape: "\\", line_ending: "lf"})
    expect C.parse_csv(backslash_rendered, {escape: "\\"}).rows to be backslash.rows
    set combined to C.from_rows([["a", "b"], ["x\"y\\z,q", "w"]])
    set combined_rendered to C.to_csv(combined, {escape: "\\", line_ending: "lf"})
    expect C.parse_csv(combined_rendered, {escape: "\\"}).rows to be combined.rows
    set quoted to C.to_csv(C.from_rows([["a", "b"], ["x\"y", "z"]]), {escape: "\\", quote_all: yes, line_ending: "lf"})
    expect C.parse_csv(quoted, {escape: "\\"}).rows to be [["x\"y", "z"]]
end
test "writer rejects unsafe fields when quoting is disabled"
    import data_csv_table to C
    set safe to C.from_rows([["a", "b"], ["x", "y z"]])
    expect C.to_csv(safe, {quote: nothing, line_ending: "lf"}) to be "a,b\nx,y z\n"
    set bad_tables to [C.from_rows([["a"], [" x"]]), C.from_rows([["a"], ["x\ny"]]), C.from_rows([["a"], ["x,y"]]), C.from_rows([["a"], ["﻿x"]])]
    set all_rejected to yes
    for each bad_table in bad_tables
        set rejected to no
        try
            C.to_csv(bad_table, {quote: nothing})
        catch error of Runtime failure
            expect contains(failure.message, "data_csv_table:") to be yes
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    set comment_rejected to no
    try
        C.to_csv(C.from_rows([["a"], ["#x"]]), {quote: "", comment: "#"})
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set comment_rejected to yes
    end
    expect comment_rejected to be yes
    set quote_all_rejected to no
    try
        C.to_csv(safe, {quote: nothing, quote_all: yes})
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set quote_all_rejected to yes
    end
    expect quote_all_rejected to be yes
end
test "malformed quoted input is rejected with strict mode"
    import data_csv_table to C
    set bad_sources to ["a,\"unterminated", "a,b\"c", "a,\"x\"y", "a,\"x\\", "\"", "a,\"b\"\"x", "a,\"b\" ,c"]
    set all_rejected to yes
    for each bad_source in bad_sources
        set rejected to no
        try
            if bad_source is "a,\"x\\" then
                C.parse_csv(bad_source, {escape: "\\"})
            else
                C.parse_csv(bad_source)
            end
        catch error of Runtime failure
            expect contains(failure.message, "data_csv_table:") to be yes
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    expect C.parse_rows("\"a\"\"b\"") to be [["a\"b"]]
    expect C.parse_rows("\"\"\"\"") to be [["\""]]
end
test "lenient parsing keeps literal quotes and trailing text"
    import data_csv_table to C
    set lenient to C.parse_csv("a,b\"c\n", {strict: no})
    expect lenient.header to be ["a", "b\"c"]
    set after_quote to C.parse_csv("a,b\n\"x\"y,z\n", {strict: no})
    expect after_quote.rows to be [["xy", "z"]]
    set spaced to C.parse_csv("a,b\n\"x\" \t,y\n", {allow_space_after_quote: yes})
    expect spaced.rows to be [["x", "y"]]
    set strict_rejected to no
    try
        C.parse_csv("a,b\n\"x\" ,y\n")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set strict_rejected to yes
    end
    expect strict_rejected to be yes
    set vertical_rejected to no
    try
        C.parse_csv("a,b\n\"x\",y\n", {allow_space_after_quote: yes})
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set vertical_rejected to yes
    end
    expect vertical_rejected to be yes
end
test "column selection accepts names and indexes consistently"
    import data_csv_table to C
    set table to C.from_rows([["name", "age", "city"], ["Ada", "36", "London"], ["Bob", "40", "Paris"]])
    set subset to C.select_columns(table, [2, 0])
    expect subset.header to be ["city", "name"]
    expect subset.rows to be [["London", "Ada"], ["Paris", "Bob"]]
    set duplicated to C.select_columns(table, [0, 0], {allow_duplicate_headers: yes})
    expect duplicated.header to be ["name", "name"]
    expect duplicated.rows to be [["Ada", "Ada"], ["Bob", "Bob"]]
    set empty_subset to C.select_columns(table, [])
    expect empty_subset.header to be []
    expect empty_subset.rows to be [[], []]
    expect C.select_col(table, 1) to be ["36", "40"]
    expect C.column_values(table, "city") to be ["London", "Paris"]
    set missing_rejected to no
    try
        C.select_columns(table, [0, "missing"])
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set missing_rejected to yes
    end
    expect missing_rejected to be yes
end
test "filtering handles ragged rows, canonical scalars, and case folding"
    import data_csv_table to C
    set table to C.from_rows([["name", "age", "active"], ["Ada", "36", yes], ["Bob"], ["Cy", "", no]])
    expect C.filter_eq(table, "age", "").rows to be [["Bob"], ["Cy", "", "false"]]
    expect C.filter_eq(table, "active", yes).rows to be [["Ada", "36", "true"]]
    expect C.filter_eq(table, "age", 36).rows to be [["Ada", "36", "true"]]
    expect C.filter_eq(table, "name", "ada", {case_sensitive: no}).rows to be [["Ada", "36", "true"]]
    expect C.filter_contains(table, "name", "A", {case_sensitive: no}).rows to be [["Ada", "36", "true"]]
    expect C.filter_contains(table, "age", "3").rows to be [["Ada", "36", "true"]]
    expect C.filter_eq(table, "name", "Zoe").rows to be []
end
test "grouping supports numeric indexes, empty and unusual keys"
    import data_csv_table to C
    set table to C.from_rows([["name", "city"], ["Ada", "London"], ["Bob", "Paris"], ["Ada", "Paris"], ["Eve", ""], ["Cy", ""]])
    set by_index to C.group_count(table, 1)
    expect keys(by_index) to be ["London", "Paris", ""]
    expect collections.field(by_index, "Paris") to be 2
    expect collections.field(by_index, "") to be 2
    expect C.group_count(table, "name") to be {Ada: 2, Bob: 1, Eve: 1, Cy: 1}
    set unusual to C.from_rows([["key"], ["a b"], ["c,d"], ["a b"]])
    expect C.group_counts(unusual, "key") to be [{value: "a b", count: 2}, {value: "c,d", count: 1}]
    expect C.group_count(C.from_rows([["a"]]), "a") to be {}
end
test "mutations reject invalid indexes, names, widths, and payloads"
    import data_csv_table to C
    set table to C.from_rows([["a", "b"], ["1", "2"]], {strict_width: yes})
    set bad_indexes to [["text", "a"], [0.5, "a"], [-1, "a"], [9, "a"]]
    set all_indexes_rejected to yes
    for each bad_index in bad_indexes
        set rejected to no
        try
            C.get_cell(table, bad_index[0], bad_index[1])
        catch error of Runtime failure
            expect contains(failure.message, "data_csv_table:") to be yes
            set rejected to yes
        end
        if rejected is no then
            set all_indexes_rejected to no
        end
    end
    expect all_indexes_rejected to be yes
    set column_rejected to no
    try
        C.set_cell(table, 0, "missing", "x")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set column_rejected to yes
    end
    expect column_rejected to be yes
    set non_table_rejected to no
    try
        C.set_cell([["a"], ["1"]], 0, "a", "x")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set non_table_rejected to yes
    end
    expect non_table_rejected to be yes
    set row_payload_rejected to no
    try
        C.add_row(table, "not a row")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set row_payload_rejected to yes
    end
    expect row_payload_rejected to be yes
    set width_rejected to no
    try
        C.add_row(table, ["3"])
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set width_rejected to yes
    end
    expect width_rejected to be yes
    set name_rejected to no
    try
        C.add_column(table, 5, ["x"], "")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set name_rejected to yes
    end
    expect name_rejected to be yes
    set values_rejected to no
    try
        C.add_column(table, "c", "x", "")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set values_rejected to yes
    end
    expect values_rejected to be yes
    set extra_values_rejected to no
    try
        C.add_column(table, "c", [1, 2, 3], "")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set extra_values_rejected to yes
    end
    expect extra_values_rejected to be yes
    set duplicate_rejected to no
    try
        C.add_column(table, "a", ["9"], "")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set duplicate_rejected to yes
    end
    expect duplicate_rejected to be yes
end
test "mutations preserve options and allow documented duplicate columns"
    import data_csv_table to C
    set table to C.from_rows([["a"], ["1"]], {allow_duplicate_headers: yes, source: "unit", custom_flag: "keep"})
    set added to C.add_column(table, "a", ["2"], "")
    expect added.header to be ["a", "a"]
    expect added.rows to be [["1", "2"]]
    expect added.index.a to be 0
    expect added.options.source to be "unit"
    expect added.options.custom_flag to be "keep"
    set updated to C.set_cell(added, 0, 1, "9")
    expect updated.rows to be [["1", "9"]]
    expect updated.options.custom_flag to be "keep"
    set appended to C.add_row(updated, ["3", "4"])
    expect appended.rows to be [["1", "9"], ["3", "4"]]
    expect appended.options.custom_flag to be "keep"
end
test "record conversion handles sparse, scalar, wide, and invalid records"
    import data_csv_table to C
    set table to C.from_records([{a: yes, b: no, c: nothing, d: 1.5}, {a: "x"}], {allow_lossy_projection: yes})
    expect table.header to be ["a", "b", "c", "d"]
    expect table.rows to be [["true", "false", "", "1.5"], ["x", "", "", ""]]
    expect C.to_csv(table, {line_ending: "lf"}) to be "a,b,c,d\ntrue,false,,1.5\nx,,,\n"
    set weird to C.from_rows([["first name", "b-c", ""], ["Ada", "2", "3"]])
    set records to C.to_records(weird)
    expect collections.field(records[0], "first name") to be "Ada"
    expect collections.field(records[0], "b-c") to be "2"
    expect collections.field(records[0], "") to be "3"
    set invalid_rejected to no
    try
        C.from_records([{a: "1"}, "bad"])
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set invalid_rejected to yes
    end
    expect invalid_rejected to be yes
    set empty_headered to C.from_records([], {header: ["a", "b"]})
    expect empty_headered.header to be ["a", "b"]
    expect empty_headered.rows to be []
end
test "parse, parse_table, and from_csv are direct parse_csv aliases"
    import data_csv_table to C
    set source to "a,b\n1,2\n"
    set parsed to C.parse(source)
    set parsed_table to C.parse_table(source)
    set from_csv_table to C.from_csv(source)
    expect parsed.header to be ["a", "b"]
    expect parsed.rows to be [["1", "2"]]
    expect parsed_table.header to be parsed.header
    expect parsed_table.rows to be parsed.rows
    expect from_csv_table.header to be parsed.header
    expect from_csv_table.rows to be parsed.rows
    expect C.to_csv(C.parse(source, {line_ending: "lf"}), {line_ending: "lf"}) to be source
end
test "wide tables with thousands of unique columns stay linear"
    import data_csv_table to C
    set width to 3000
    set header to []
    set row to []
    set index to 0
    while index < width
        set header to push(header, "c" + to_text(index))
        set row to push(row, to_text(index))
        set index to index + 1
    end
    set table to C.from_rows([header, row])
    expect C.column_count(table) to be width
    expect C.select_col(table, "c0") to be ["0"]
    expect C.select_col(table, "c1500") to be ["1500"]
    expect C.select_col(table, "c2999") to be ["2999"]
    set rendered to C.to_csv(table, {line_ending: "lf"})
    set parsed to C.parse_csv(rendered)
    expect C.column_count(parsed) to be width
    expect C.row_count(parsed) to be 1
    expect C.select_col(parsed, "c1500") to be ["1500"]
    expect parsed.rows to be table.rows
    expect C.to_csv(parsed, {line_ending: "lf"}) to be rendered
    set records to C.to_records(table)
    expect length(records) to be 1
    expect collections.field(records[0], "c0") to be "0"
    expect collections.field(records[0], "c2999") to be "2999"
    set restored to C.from_records(records)
    expect C.column_count(restored) to be width
    expect restored.rows to be table.rows
end
test "group_count handles ten thousand distinct keys in first-seen order"
    import data_csv_table to C
    set rows to [["id", "group"]]
    set expected_names to []
    set expected_values to []
    set index to 0
    while index < 10000
        set key to "k" + to_text(index)
        set rows to push(rows, [to_text(index), key])
        set expected_names to push(expected_names, key)
        set expected_values to push(expected_values, 1)
        set index to index + 1
    end
    set table to C.from_rows(rows)
    set counts to C.group_count(table, "group")
    set names to keys(counts)
    expect names to be expected_names
    expect values(counts) to be expected_values
    expect names[0] to be "k0"
    expect names[5000] to be "k5000"
    expect names[9999] to be "k9999"
end
test "parse_csv keeps unknown options across derived tables"
    import data_csv_table to C
    set table to C.parse_csv("a,b\n1,2\n", {source: "unit", custom_flag: "keep"})
    expect table.options.source to be "unit"
    expect table.options.custom_flag to be "keep"
    set derived to C.set_cell(table, 0, "a", "9")
    expect derived.options.source to be "unit"
    expect derived.options.custom_flag to be "keep"
    set added to C.add_column(table, "c", ["x"], "f")
    expect added.options.custom_flag to be "keep"
    set filtered to C.filter_eq(table, "a", "1")
    expect filtered.options.custom_flag to be "keep"
    set selected to C.select_columns(table, ["b"])
    expect selected.options.custom_flag to be "keep"
end
test "writer combine include_header, trailing_newline, and raw row lists"
    import data_csv_table to C
    set header_only to C.from_rows([["a", "b"]])
    expect C.to_csv(header_only, {line_ending: "lf", trailing_newline: no}) to be "a,b"
    expect C.to_csv(header_only, {include_header: no, trailing_newline: yes}) to be ""
    set raw to [["x", "y"], ["1", "2"]]
    expect C.to_csv(raw, {include_header: no, line_ending: "lf"}) to be "x,y\n1,2\n"
    expect C.to_csv(raw, {include_header: yes, line_ending: "lf"}) to be "x,y\n1,2\n"
    expect C.to_csv([], {line_ending: "lf"}) to be ""
end
test "option validation rejects incompatible characters and non-record options"
    import data_csv_table to C
    set bad_options to [{delimiter: ".", quote: "."}, {delimiter: ".", escape: "."}, {quote: ".", escape: "."}, {separator: ".", quote_char: "."}, {separator: ".", escape_char: "."}, {quote_char: ".", escape_char: "."}, {line_ending: "diagonal"}, {header: "nope"}, {comment: "\r\n"}, {comment: ",#"}, {comment: "\"#"}]
    set all_rejected to yes
    for each bad_option in bad_options
        set rejected to no
        try
            C.parse_rows("a.b\n", bad_option)
        catch error of Runtime failure
            expect contains(failure.message, "data_csv_table:") to be yes
            set rejected to yes
        end
        if rejected is no then
            set all_rejected to no
        end
    end
    expect all_rejected to be yes
    set rows_non_record_rejected to no
    try
        C.parse_rows("a,b\n", "not options")
    catch error of Runtime failure
        expect contains(failure.message, "data_csv_table:") to be yes
        set rows_non_record_rejected to yes
    end
    expect rows_non_record_rejected to be yes
end
test "parser and writer stress with large fields and repeated round-trips"
    import data_csv_table to C
    set big to "x"
    while length(big) < 50000
        set big to big + big
    end
    set big to text.slice(big, 0, 50000)
    set field_table to C.parse_csv("id,payload\n1,\"" + big + "\"\n")
    expect length(field_table.rows[0][1]) to be 50000
    expect field_table.rows[0][1] to be big
    expect C.to_csv(field_table, {line_ending: "lf"}) to be "id,payload\n1," + big + "\n"
    set source to "id,group,value\n"
    set index to 0
    while index < 1200
        set source to source + to_text(index) + ",g" + to_text(index % 12) + "," + to_text(index * 3) + "\n"
        set index to index + 1
    end
    set table to C.parse_csv(source)
    expect C.row_count(table) to be 1200
    expect C.column_count(table) to be 3
    set counts to C.group_count(table, "group")
    expect length(keys(counts)) to be 12
    expect collections.field(counts, "g0") to be 100
    expect collections.field(counts, "g11") to be 100
    set cycling to table
    set round to 0
    while round < 3
        set cycling to C.parse_csv(C.to_csv(cycling))
        set round to round + 1
    end
    expect cycling.rows to be table.rows
end
test "add_column pads mixed ragged rows with empty values"
    import data_csv_table to C
    set mixed to C.add_column(C.from_rows([["a", "b"], ["1"], ["2", "3", "extra"]]), "c", [], nothing)
    expect mixed.header to be ["a", "b", "c"]
    expect mixed.rows to be [["1", "", ""], ["2", "3", "", "extra"]]
    expect C.select_col(mixed, "c") to be ["", ""]
end
test "select_columns handles wide raw-list tables without repeated revalidation"
    import data_csv_table to C
    set width to 400
    set header to []
    set col to 0
    while col < width
        set header to push(header, "c" + to_text(col))
        set col to col + 1
    end
    set raw to [header]
    set row_index to 0
    while row_index < 5
        set row to []
        set col to 0
        while col < width
            set row to push(row, to_text(row_index) + ":" + to_text(col))
            set col to col + 1
        end
        set raw to push(raw, row)
        set row_index to row_index + 1
    end
    set names to []
    set pos to 0
    while pos < width
        set names to push(names, "c" + to_text(width - 1 - pos))
        set pos to pos + 1
    end
    set selected to C.select_columns(raw, names)
    expect selected.header to be names
    expect C.row_count(selected) to be 5
    expect selected.rows[0][0] to be "0:399"
    expect selected.rows[0][399] to be "0:0"
    expect selected.rows[4][0] to be "4:399"
    expect selected.rows[4][399] to be "4:0"
end
