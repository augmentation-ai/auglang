# Port a function, then verify its callers

Start with bounded, deterministic functions. Record accepted and rejected
inputs and the original output before translation. Isolate I/O, allocation,
foreign callbacks and exception handling behind a small boundary.

```sh
printf '%s\n' 'fn add(a: i64, b: i64) -> i64 { a + b }' >add.rs
printf '%s\n' 'int add(int a, int b) { return a + b; }' >add.c
printf '%s\n' 'def add(a: int, b: int) -> int:' '    return a + b' >add.py
auglang port add.rs --lang rust >from_rust.aug
auglang port add.c --lang c >from_c.aug
auglang port add.py --lang python >from_python.aug
auglang port-migrate --lang rust add.rs
auglang port-migrate --lang c add.c
auglang port-migrate --lang python add.py
auglang check from_c.aug
```

The migration report describes parsing and checking. Establish behavioral
parity separately. If a location points to an unsupported construct,
extract a smaller function and recheck. Keep a negative test for each
rejection. Avoid executing untrusted source during comparison.

| Input | Check before accepting the port |
|---|---|
| Rust | Ownership and borrow assumptions, integer overflow mode, error variants |
| C | Integer widths and signedness, nullability, aliasing and ABI layout |
| Python | Unbounded integers, negative floor division and remainder, exceptions |

For each generated module append the following test if the function
keeps its name. Run `auglang test from_c.aug` and repeat for both peers.

```aug
test "signed addition" effect[Pure]
  assert add(2, 3) == 5
  assert add(-2, 2) == 0
end
```

Build each with `auglang build from_c.aug --run-tests -o check_add`
and run `./check_add`. Compare matching vectors with the reference in
its defined range. Record inputs, outputs, exit status, target and compiler
hash. Report exact bit matches separately from tolerance checks and
intentional rejections.

Use `auglang mutate demo.aug` on the README example. Removing only the
second assertion leaves the changed argument in `main` undetected.
Restoring it kills all three evaluator mutants. For a compiled campaign,
change one expression per copy, compile each and run the unchanged
oracle. Count compile errors separately. A surviving mutation needs a
new distinguishing case or an explanation of equivalent behavior.
