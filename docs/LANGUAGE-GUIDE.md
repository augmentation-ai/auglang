# Reading and writing AugLang

Read the [core grammar](../SPEC.md) alongside [ns1.aug](../examples/ns1.aug).
Declare the module first. Import modules before declarations. A `schema`
groups named fields. `Bounds[Int]` instantiates one type. A function can
require an ordering constraint on its type argument.

```aug
fn maximum[T: Ord](left: T, right: T) -> T effect[Pure]
  if left > right
    return left
  end
  return right
end
```

Use `Int` for checked integers, `Bool` for conditions, `Str` for text,
`Bytes` for binary data and `Unit` for no value. `List[Int]` holds
integers. Use `len` before indexing. A `Range[0, 7, Int]` index still
requires a length check on a shorter list. `std.vec` includes `vec_sum`.
Use `let mut i = 0` and `i = i + 1` in a `while` block. Close each block
with `end`. A local `fn` expression can capture an outer binding.

The integer map in `std.map` stores alternating keys and values. Rebind
the result of `map_put(pairs, key, value)`. Retrieve the newest value
with `map_get(pairs, key, fallback)`. Keep the list length even.

## What the checker enforces

Effect declarations describe allowed operations at compile time. Keep
arithmetic in `effect[Pure]` and move socket operations to `effect[Io]`.
An effect set like `effect[Mutate, Crypto, ReadOnly]` permits several
classes. This is the checked part of the algebraic effects model. Do
not assume general resumable handlers or an operating-system sandbox.

```aug
fn deploy(1 lock: LockToken, cfg: Scoped[Prod] Bytes, force_rollback: Bool) -> Result[Unit, Str] effect[Mutate]
  if is_healthy(cfg) && !force_rollback
    let _ = release_lock(lock)
    return Ok(unit)
  else
    let _ = hold_on_rollback(lock)
    return Err("unhealthy")
  end
end
```

The `1` prefix denotes **One**. Each path consumes the lock once.
Returning `Err` alone leaves the resource unconsumed. Use `is_ok` and
`is_err` in caller tests to cover both outcomes. See the
[complete example](../examples/tx_deploy_lock.aug). Ordinary integer
socket handles still need explicit closure.

## Threads and foreign functions

With `std.thread`, spawn an integer worker through `thread_spawn_i64`,
retain its handle and call `join_i64`. For independent indices use
`par_for_i64(start, stop, threads, fn_ref)`. Avoid sharing mutable state.
Bound worker counts and handle spawn failure before joining. These
intrinsics do not imply every binding is safe to share.

Export the README function with the C11 backend.

```sh
auglang build demo.aug --emit staticlib -o libdemo.a --emit-header demo.h --exports twice
```

Include `demo.h` in the caller, follow its status codes and output
parameter declarations, and link `libdemo.a` after the caller object.
For the other direction start with a small C prototype, inspect
`auglang bindgen add.h --to abi`, check widths, lifetimes and error
returns, then generate bindings with `--to aug`. Treat the declaration
as an assumption about the foreign implementation.
