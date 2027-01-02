# From source to a measured artifact

## Pipeline

The CLI parses AugLang or its alternate representation, resolves imports
and checks types, effects and linear use. The evaluator runs tests.
Native builds lower supported constructs to C11 or emit machine code
for a target subset. No tracing GC is required for the native examples.
Inspect each binary for its own libraries and ABI requirements.

| Path | Use and limits |
|---|---|
| c11 | Host compiler, system library calls, archive and header exports, shared objects and JNI bindings |
| x64-elf | Direct Linux x86-64 ELF for supported computations |
| arm64-elf | Direct Linux AArch64 ELF, with NEON emission for selected vectorizable operations |
| wasm32 | `--emit wasm` or `--emit webgpu-bundle`. A prior test executed WASM in Node and checked the GPU pipeline offline. |
| android-arm64 | `--graphics vulkan --emit-only` for generation. A separate ARM64 ET_DYN launcher showed 16 KiB alignment. JNI host checks and SPIR-V validation do not establish device performance. |

From the README demo try these builds.

```sh
auglang build demo.aug --backend x64-elf -o demo.x64
auglang build demo.aug --target linux-arm64 --backend arm64-elf -o demo.arm
auglang build demo.aug --target wasm32 --emit wasm -o demo.wasm
file demo.x64 demo.arm demo.wasm
readelf -d demo
readelf --version-info demo
```

## Replaying a proof

```sh
f=examples/foundation/checked_rules.aug
auglang prove "$f" >rules.proof
auglang prove "$f" --verify rules.proof
printf '%s\n' 'module test_case' 'fn main() -> Int effect[Pure]' '  return 2 + 40' 'end' >left.aug
auglang superopt left.aug >right.aug
auglang verify-rewrite left.aug right.aug >rewrite.proof
auglang verify-rewrite left.aug right.aug --receipt rewrite.proof
```

See [proof rules](OPTIMIZATION-AND-PROOFS.md). Keep the original when
verification fails. The verifier can reject an optimizer proposal, including
the README doubling rewrite. For a fail-closed AST SHA-256 pin, obtain an
approved digest independently and check before building an immutable input.

```sh
expected=ab5b794a3227b0722704d0664cae3be3f76d322bfb4fce4d93d346cd9ea6bac3
actual=$(auglang hash demo.aug) || exit 65
test "$actual" = "$expected" || exit 65
```

The digest covers structure. Pin the toolchain and external dependencies
separately. A matching digest does not establish semantic correctness.

## Paired pseudorandom workloads

Median wall time in milliseconds over seven rotating-order executions.
Every stdout value matched. Timings include launch and output at 1 ms
resolution. A 1 ms reading is near the resolution limit.

| Workload | Direct x64 | C11 | GCC | Rust |
|---|---:|---:|---:|---:|
| Dot | 7 | 85 | 6 | 8 |
| Hash | 16 | 17 | 21 | 17 |
| Sort | 4 | 46 | 15 | 20 |
| Scan | 1 | 2 | 55 | 26 |
| Route | 1 | 2 | 67 | 96 |

[Raw runs](samples.json) include the previous direct build as parent.
The compiler input revision used for these numbers preceded packaging
and identified as 2.1.0. These are measurements of that revision.
The 3.0.0 packaging changes version metadata, precompiles fixed inputs
and locates native helpers relative to the installed executable.
Both AugLang backends used --opt 3. GCC 14.2.0 used -O3 -march=native.
Rust 1.99.1 used -C opt-level=3 -C target-cpu=native.
Replay the four current columns in an empty working directory.

```sh
root=$PWD
work=$(mktemp -d)
(cd "$work" && make -s -f "$root/docs/bench/Makefile" AUG="$root/bin/auglang" bench)
```

The [driver](bench/Makefile) derives the C and Rust inputs from the
same five loops. The fixed seeds make the sequences reproducible.
Scan generates 24 million bytes. Route classifies 20 million generated
method and path pairs. Both recognize a bounded affine recurrence,
compose 32 updates, and count masked classes using AVX2 and POPCNT
when available. Every state contributes. Other loop shapes and CPUs
can take scalar paths. No disk reads, HTTP parsing or socket I/O enter
these timings. Hash keeps the serial dependency. Direct Dot checks
operand ranges before accepting a vector reduction. Direct Sort
unrolls adjacent comparisons. The C11 path lacks those two optimizations.

## Native compilation boundaries

The compiler specializes the tested Int and Bool collection instances,
then uses immutable cells in a 65536-word arena. Stored unary Pure
closures carry a tag and captured values. Result propagation works at
a let binding. An explicit nested generic call such as empty_vec[Vec[Int]]
is outside the parser subset. The optimizer rejected some lowered
loops during verification. Direct collection builds report the use of
baseline IR. Allocation is bounded and general closure support is incomplete.

For a supported single-module x64 main, use --merkle-cache DIR with
a trusted private directory. The compiler checks canonical source and
revalidates cached machine-code leaves. Altered entries cause status
65. A one-function edit reused one of two leaves. Clean and incremental
build medians both measured 4 ms in the final seven pairs. This path
does not combine with collection lowering, imports or explicit C11.
Keep source, output and cache paths distinct.
