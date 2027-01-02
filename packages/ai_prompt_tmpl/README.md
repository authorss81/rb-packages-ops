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
underscore are ignored. Variable names are dot-separated non-empty identifier
segments starting with an ASCII letter or underscore, with internal hyphens
allowed but trailing hyphens, leading/trailing dots, and consecutive dots
rejected. At most 64 dot-separated segments are accepted; deeper names are
ignored consistently by both `extract_vars` and `render`. A malformed opener consumes its offending opener bytes
so it cannot fall through into an overlapping shorter opener (for example
`{{x}` is not parsed as `{x}`). A non-text or invalid-UTF-8 template is refused.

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

Text values are inserted directly after strict UTF-8 validation. Lists and
records render as JSON; booleans render as canonical JSON `true`/`false` (also in
`estimate_tokens` and `format_chat`); other scalar values use `to_text`. Non-finite numbers anywhere in
the variables tree are refused even when unreferenced. The variables tree enforces
cumulative character and node budgets across all referenced values, and unique
variable groups are serialized under a shared output-character budget. In
`"keep"` and `"empty"` modes an explicit `nothing`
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
the ratio. A single-field `{content: text}` or `{content: nothing}` record (and
the equivalent `text` key) uses explicit message-content estimation: text is
estimated directly and an explicit `nothing` content still charges the
serialized JSON null (`1` token at the default ratio). Every other record,
including role-bearing chat messages and records with any sibling fields,
estimates the exact bounded JSON representation that `render` emits. A list
sums the estimate of its items.

### `truncate_budget(text, max_tokens, options)`

Return text that fits inside the token budget. Text already inside the budget
is returned unchanged. The character budget is `max_tokens * chars_per_token`.

`options` is an optional record:

| Option | Meaning |
| --- | --- |
| `chars_per_token` | Characters per token, default `4` |
| `suffix` | Text appended after truncation, kept inside the budget; returned intact when it exactly fills the budget, and dropped (never truncated) when it exceeds the budget |
| `keep` | `"start"` (default) or `"end"` |

```redblue
expect ai_prompt_tmpl.truncate_budget("hello world", 2) to be "hello wo"
expect ai_prompt_tmpl.truncate_budget("hello world", 2, {suffix: "..."}) to be "hello..."
```

A budget of zero or less returns an empty string. The budget may also be a
record with one or more of `tokens`, `max_tokens`, or `budget`, resolved in that
precedence order. Every present recognized alias must be a finite number; any
invalid, non-finite, or `nothing` alias is refused rather than skipped.
Non-text input, invalid UTF-8 input, inputs over 1,000,000 characters, or a
missing numeric budget are refused (including on zero/short-budget early
returns). Cuts respect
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

Plain style produces one escaped `role: content` line per message, joined by
newlines; `text` is an alias of `plain`, and `openai` is an explicit alias of
`plain` with that same wire format (including `assistant:` for
`add_generation_prompt`). Unknown styles and
malformed messages are refused, including records with none of the recognized
role/content fields (`role`, `from`, `author`, `content`, `text`, `message`).
Non-text content uses the same bounded JSON coercion as `render` and
`estimate_tokens` for every structured value, including integer lists such as
`[65, 66]` (serialized as `[65, 66]`, never implicitly decoded as UTF-8). Callers
holding raw byte lists must decode explicitly with `bytes.text(...)` before
passing text content. All record aliases are validated fail-closed before
rendering, and records are field-capped before bounded serialization/token
traversals. Character caps are paired with a 4x-plus UTF-8 byte quota so valid
multibyte text near a character cap is accepted. Message content is escaped for backslashes,
control characters, invisible Unicode format characters (including zero-width
characters, bidi overrides, Mongolian free variation selectors, BMP variation
selectors, and tag characters), and every Unicode 16.0 scalar whose NFKC
compatibility fold emits ASCII token-name characters, underscores, hyphens, or
`< > | [ ]` delimiters (verified exhaustively against a generated oracle), so
content cannot forge chat turns or smuggle instructions. Invalid UTF-8 scalars
are refused rather than emitted raw.

### Host record admission contract

`MAX_RECORD_FIELDS` is `4096`. Package entry points refuse records exceeding
this cap (and fixed-schema options reject any unrecognized fields without
enumerating keys), but Pure Redblue has no bounded key-count or key-iterator
primitive (`[BLOCKED_BY_CORE]`, see `docs/ledger/ai_prompt_tmpl.md`). Until core
provides one, hosts must also reject untrusted records with more than 4096 fields
before passing them into `render`, `estimate_tokens`, `format_chat`, or other
public entry points, so oversized records cannot force an unbounded `keys()`
materialization before package-side refusal.

## Tests

Run the package test suite from the package directory:

```sh
rb test tests/ai_prompt_tmpl_test.rbl
```

## License

MIT
