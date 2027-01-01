# ai_prompt_tmpl

A dependency-free, pure-Redblue toolkit for structured LLM prompt templates.
It renders variables into prompt text, estimates token budgets, truncates text
to a budget, formats chat transcripts, and discovers template variables.

## Installation

Copy the `ai_prompt_tmpl` package into a Redblue project and import it:

```redblue
import ai_prompt_tmpl
```

The package source lives in `src/ai_prompt_tmpl.rbl`; the runtime module copy is
`modules/ai_prompt_tmpl.rbl`.

## API

### `extract_vars(template)`

Return the variable names in a template, in first-appearance order, without
duplicates. Four placeholder forms are recognised:

| Form | Example |
| --- | --- |
| Angle | `<<name>>` |
| Double brace | `{{user.name}}` |
| Single brace | `{topic}` |
| Dollar brace | `${extra}` |

```redblue
set names to ai_prompt_tmpl.extract_vars("Hi <<name>>, about {topic}")
// ["name", "topic"]
```

Malformed braces, empty names, and names that do not start with a letter or
underscore are ignored. A non-text template is refused.

### `render(template, variables, options)`

Replace placeholders with values from a record. Dotted names read nested
records (`{user.name}`). Missing variables are kept unchanged by default.

`options` is an optional record:

| Option | Meaning |
| --- | --- |
| `missing` | `"keep"` (default), `"empty"`, `"error"`, or `"strict"` |

```redblue
set prompt to ai_prompt_tmpl.render("Hello <<name>>", {name: "Ada"})
// "Hello Ada"

set safe to ai_prompt_tmpl.render("Hello <<name>>", {}, {missing: "empty"})
// "Hello "
```

Text values are inserted directly. Lists and records render as JSON; other
values use `to_text`. In `"keep"` and `"empty"` modes an explicit `nothing`
value renders as an empty string; in `"error"` and `"strict"` modes it is
treated as missing and refused with a catchable runtime failure.

### `estimate_tokens(value, options)`

Estimate tokens with a deterministic four-characters-per-token approximation
(the same ratio used by `truncate_budget`). Empty text is `0`.

```redblue
expect ai_prompt_tmpl.estimate_tokens("hello world") to be 3
expect ai_prompt_tmpl.estimate_tokens(["hello", "world"]) to be 4
```

`options` can be a record with `chars_per_token`, or a number used directly as
the ratio. Records with `content` or `text` fields estimate that field; a list
sums the estimate of its items.

### `truncate_budget(text, max_tokens, options)`

Return text that fits inside the token budget. Text already inside the budget
is returned unchanged. The character budget is `max_tokens * chars_per_token`.

`options` is an optional record:

| Option | Meaning |
| --- | --- |
| `chars_per_token` | Characters per token, default `4` |
| `suffix` | Text appended after truncation, kept inside the budget |
| `keep` | `"start"` (default) or `"end"` |

```redblue
expect ai_prompt_tmpl.truncate_budget("hello world", 2) to be "hello wo"
expect ai_prompt_tmpl.truncate_budget("hello world", 2, {suffix: "..."}) to be "hello..."
```

A budget of zero or less returns an empty string. Non-text input, inputs over
1,000,000 characters, or a missing numeric budget are refused. Cuts respect
grapheme boundaries; direct and windowed boundary paths share one Unicode
extend classification, and cluster scans are bounded so pathological runs of
combining marks or regional indicators cannot cause quadratic work.

### `format_chat(messages, options)`

Format chat messages as ChatML by default:

```redblue
set messages to [
    {role: "system", content: "Be nice."},
    {role: "user", content: "Hello"}
]
set prompt to ai_prompt_tmpl.format_chat(messages)
```

Each message may be a record, a `[role, content]` pair, or plain text (treated
as a user message). Record aliases include `from`/`author` for the role and
`text`/`message` for the content. A record with a `messages` list is also
accepted.

`options` is an optional record or style text:

| Option | Meaning |
| --- | --- |
| `style` | `"chatml"` (default), `"plain"`, `"text"`, or `"openai"` |
| `add_generation_prompt` | `yes` to append an assistant turn start |

Plain style produces one `role: content` line per message. Unknown styles and
malformed messages are refused, including records with none of the recognized
role/content fields (`role`, `from`, `author`, `content`, `text`, `message`).
Non-text content uses JSON coercion except that non-empty lists of integer bytes
`0..255` are decoded as UTF-8 (invalid UTF-8 is refused); empty lists and other
lists retain JSON coercion. Byte-list validation is length-capped by the value
node limit before scanning entries, and records are field-capped before
bounded serialization/token traversals. Message content is escaped for backslashes,
control characters, invisible Unicode format characters (including zero-width
characters, bidi overrides, Mongolian free variation selectors, BMP variation
selectors, and tag characters), and compatibility delimiter lookalikes so
content cannot forge chat turns or smuggle instructions. Invalid UTF-8 scalars
are refused rather than emitted raw.

## Tests

Run the package test suite from the package directory:

```sh
rb test tests/ai_prompt_tmpl_test.rbl
```

## License

MIT
