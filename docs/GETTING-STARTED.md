# First five minutes on Linux

Start in the extracted release root on Linux x86-64 with glibc 2.39
or newer, Bash, GNU coreutils and findutils. Native C11 builds also
need a C compiler and binutils. Verify the SHA-256 of SHA256SUMS against
an independently obtained release digest before installation.
Choose a new absolute directory whose parent exists. No administrator
access or network connection is needed.

```sh
sha256sum SHA256SUMS
sha256sum --strict --quiet -c SHA256SUMS
```

Choose `bash install.sh "$HOME/auglang-3.0.0"` or the equivalent
`make install PREFIX="$HOME/auglang-3.0.0"`. Both refuse to replace
an existing path. Keep the release root for examples and documentation.

```sh
export PATH="$HOME/auglang-3.0.0/bin:$PATH"
auglang --version
```

Install a new version alongside the old one. To roll back, restore
your previous PATH. To uninstall, remove only the directory you created.

Expect `auglang 3.0.0`. If a different version appears, check
`command -v auglang`. Copy the [README module](../README.md) to
`demo.aug`, then run the following in a fresh directory.

```sh
auglang check demo.aug
auglang test demo.aug
auglang run demo.aug --fn main
auglang build demo.aug -o demo
./demo
auglang mutate demo.aug
```

Expect one test, two assertions, a return value of 42, native output 42
and three test-killed mutations. A missing C compiler affects the native
build. A failure during `check` comes earlier. Start at the first reported
line and column and recheck after each change.

## CLI by task

| Invocation | Read the result |
|---|---|
| `check demo.aug` | Parse and check types, resources and effects |
| `fmt demo.aug --to augm` | Write the alternate representation to stdout |
| `hash demo.aug` | Print the structural digest for pinning |
| `run demo.aug --fn main` | Evaluate one entry point |
| `test demo.aug --max-steps 10000` | Bound evaluator work |
| `build demo.aug --opt 2 -o demo` | Produce a native executable |
| `prove examples/foundation/checked_rules.aug` | Capture proof obligations |
| `superopt demo.aug` | Print a candidate for independent verification |
| `mutate demo.aug` | Look for survivors in evaluator tests |
| `port add.c --lang c` | Translate supported constructs |
| `port-migrate --lang c add.c` | Read the migration report |
| `bindgen add.h --to abi` | Inspect supported foreign declarations |
| `pkg init`, `pkg lock`, `pkg verify` | Initialize an empty directory, lock and check package inputs |
| `lsp` | Start the editor language server on standard I/O |

Prefix each row with `auglang`. For editors use the absolute path from
`command -v auglang` and the single argument `lsp`. Use `auglang lsp-check
demo.aug` to inspect diagnostics without starting a client.

For example, try an exact C header inspection separately from module naming.

```sh
printf '%s\n' 'int add(int a, int b);' >add.h
auglang bindgen add.h --to abi >layout.h
auglang bindgen add.h --module add --to aug >bindings.aug
```

Combining a module name with exact ABI output is rejected. For the
negative examples, run `auglang check examples/negative/effect_escalation.aug`.
Move the operation into an appropriately declared function and check the
caller as well. If the diagnostic only provides a location, inspect the
nearest enclosing declaration before changing the effect set.

On this build the effect fixture reports `5:10: E_EFFECT_ESCALATION`.
The accompanying hint points to declarations, imports and effects.
The branch fixture reports `5:3: E_LINEAR_UNRELEASED`. Follow both
branches and consume the resource on the missing path.
