# AugLang core profile, 2.1

This compact specification covers the common subset in the examples.
Use `check` and a build on each intended target for extensions.

```text
unit       = "module" name { "import" qualified } { declaration }
declaration = function | test | schema
function   = "fn" name [type_params] "(" [parameters] ")" "->" type effects block "end"
parameter  = ["1"] name ":" type
effects    = "effect" "[" name { "," name } "]"
test       = "test" string effects block "end"
schema     = "schema" name [type_params] { name ":" type } "end"
```

Names are case sensitive. Use commas between parameters, square brackets
for type arguments and `#` for line comments. Blocks terminate with `end`.
Bind a value with `let`. Assignment requires `mut`. An `if` guard must
yield Bool. `return` produces the declared result type. A failed `assert`
fails the test. Integer arithmetic in the checked fragment traps on
overflow. Do not rely on wrapping at a foreign boundary.

A pure caller cannot invoke an I/O operation. A parameter prefixed by
`1` must be consumed once along each returning path. Exported signatures
are subject to ABI restrictions. For executable cases see
[language examples](docs/LANGUAGE-GUIDE.md) and [negative cases](examples/negative).
