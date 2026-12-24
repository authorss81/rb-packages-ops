test "stress many scalar keys parse and serialize"
    import data_toml_parse as T
    set lines to []
    set i to 0
    while i is less than 300
        set lines to push(lines, "key" + to_text(i) + " = " + to_text(i))
        set i to i + 1
    end
    set source to text.join(lines, "\n") + "\n"
    set doc to T.parse_toml(source)
    expect length(T.toml_table_keys(doc)) to be 300
    expect T.toml_get(doc, "key0") to be 0
    expect T.toml_get(doc, "key150") to be 150
    expect T.toml_get(doc, "key299") to be 299
    set rendered to T.toml_stringify(doc)
    set again to T.parse_toml(rendered)
    expect length(T.toml_table_keys(again)) to be 300
    expect T.toml_get(again, "key299") to be 299
end

test "stress a large homogeneous array"
    import data_toml_parse as T
    set items to []
    set i to 0
    while i is less than 250
        set items to push(items, to_text(i))
        set i to i + 1
    end
    set doc to T.parse_toml("numbers = [" + text.join(items, ", ") + "]\n")
    set numbers to T.toml_get(doc, "numbers")
    expect length(numbers) to be 250
    expect numbers[0] to be 0
    expect numbers[125] to be 125
    expect numbers[249] to be 249
    set again to T.parse_toml(T.toml_stringify(doc))
    expect length(T.toml_get(again, "numbers")) to be 250
    expect T.toml_get(again, "numbers.249") to be 249
end

test "stress nested arrays preserve depth and order"
    import data_toml_parse as T
    set rows to []
    set i to 0
    while i is less than 100
        set rows to push(rows, "[" + to_text(i) + ", " + to_text(i + 1) + "]")
        set i to i + 1
    end
    set source to "matrix = [" + text.join(rows, ", ") + "]\n"
    set doc to T.parse_toml(source)
    set matrix to T.toml_get(doc, "matrix")
    expect length(matrix) to be 100
    expect T.toml_get(doc, "matrix.0.0") to be 0
    expect T.toml_get(doc, "matrix.50.1") to be 51
    expect T.toml_get(doc, ["matrix", 99, 1]) to be 100
    set again to T.parse_toml(T.toml_stringify(doc))
    expect length(T.toml_get(again, "matrix")) to be 100
    expect T.toml_get(again, ["matrix", 99, 0]) to be 99
end

test "stress multi kilobyte strings with escapes"
    import data_toml_parse as T
    set parts to []
    set i to 0
    while i is less than 4000
        set parts to push(parts, "x")
        set i to i + 1
    end
    set body to text.join(parts, "")
    set doc to T.parse_toml("host = \"demo.example\"\nlong = \"" + body + "\"\npath = \"C:\\\\tmp\\\\file\"\n")
    expect length(T.toml_get(doc, "long")) to be 4000
    expect T.toml_get(doc, "path") to be "C:\\tmp\\file"
    set again to T.parse_toml(T.toml_stringify(doc))
    expect length(T.toml_get(again, "long")) to be 4000
    expect T.toml_get(again, "path") to be "C:\\tmp\\file"
end

test "stress many array tables and nested subtables"
    import data_toml_parse as T
    set lines to []
    set i to 0
    while i is less than 100
        set lines to push(lines, "[[items]]")
        set lines to push(lines, "id = " + to_text(i))
        set lines to push(lines, "name = \"item-" + to_text(i) + "\"")
        set lines to push(lines, "[items.meta]")
        set lines to push(lines, "rank = " + to_text(i * 2))
        set i to i + 1
    end
    set source to text.join(lines, "\n") + "\n"
    set doc to T.parse_toml(source)
    expect length(T.toml_get(doc, "items")) to be 100
    expect T.toml_get(doc, "items.0.id") to be 0
    expect T.toml_get(doc, "items.50.name") to be "item-50"
    expect T.toml_get(doc, "items.99.meta.rank") to be 198
    set again to T.parse_toml(T.toml_stringify(doc))
    expect length(T.toml_get(again, "items")) to be 100
    expect T.toml_get(again, "items.99.id") to be 99
    expect T.toml_get(again, "items.99.meta.rank") to be 198
end

test "stress deeply nested arrays and dotted tables"
    import data_toml_parse as T
    set open to ""
    set close to ""
    set depth to 0
    while depth is less than 50
        set open to open + "["
        set close to close + "]"
        set depth to depth + 1
    end
    set doc to T.parse_toml("deep = " + open + "7" + close + "\n")
    set path to ["deep"]
    set depth to 0
    while depth is less than 50
        set path to push(path, 0)
        set depth to depth + 1
    end
    expect T.toml_get(doc, path) to be 7
    set again to T.parse_toml(T.toml_stringify(doc))
    expect T.toml_get(again, path) to be 7

    set names to []
    set depth to 0
    while depth is less than 20
        set names to push(names, "a")
        set depth to depth + 1
    end
    set table_path to "[" + text.join(names, ".") + "]"
    set table_doc to T.parse_toml(table_path + "\nx = 1\n")
    set get_path to []
    set depth to 0
    while depth is less than 20
        set get_path to push(get_path, "a")
        set depth to depth + 1
    end
    set get_path to push(get_path, "x")
    expect T.toml_get(table_doc, get_path) to be 1
    set table_again to T.parse_toml(T.toml_stringify(table_doc))
    expect T.toml_get(table_again, get_path) to be 1
end
