# web_graphql_vars

Pure-Redblue GraphQL variable definition parser, type system, and input coercion engine:
- Type AST parser & formatter (`Int`, `Float`, `String`, `Boolean`, `ID`, `[T!]!`, nested lists)
- Operation variable definition parser (`$var: Type = default @dir`)
- Spec-compliant input coercion (single-item list wrapping, `ID` coercion, `Enum` & `InputObject` validation, default application)
- Fragment-safe variable usage extraction (`unused_variables`, `undeclared_variables`, `lookup_var`)
