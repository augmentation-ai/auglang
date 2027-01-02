# Native compiler and vector examples

The main command is bin/auglang. Keep bin/libexec together with it.
The separate bin/aug-native is a freestanding Linux x86-64 compiler
written in AugLang. It accepts a smaller language subset. It can
build a simple program without a host C compiler or executable search
path. This example returns its result as an exit code.

```sh
printf '%s\n' 'module answer' 'fn main() -> Int effect[Pure]' '  return 42' 'end' >answer.aug
PATH=/nonexistent bin/aug-native build answer.aug -o answer
rc=0
./answer || rc=$?
test "$rc" = 42
```

Three successive compiler generations were byte-identical.
A native verifier compiled with the explicit runtime extension
reproduced the 112-line test log without a C or Rust compiler in
the executable search path. The extended runtime and compiler
build inputs are separate from this binary distribution. These
checks cover the independent command. They do not establish full
command or backend equivalence.

## T-MAC and HD-v3

The library example uses a four-weight ternary lookup and exact
Hamming distances. It is an executable module. Use a fresh private
directory with Linux x86-64, GCC, sed and binutils available.

```sh
export TMPDIR=$(mktemp -d)
base64 -d examples/vector/fixture.b64 >"$TMPDIR/fixture.bin"
bin/auglang build examples/vector/driver.aug --opt 3 -o "$TMPDIR/driver"
bin/auglang build stdlib/ternary.aug --cc "$TMPDIR/driver" --opt 3 -o "$TMPDIR/kernel"
"$TMPDIR/kernel" test "$TMPDIR/fixture.bin"
```

The included compiler driver removes redundant C declarations for GCC
intrinsics, enables host instructions and disables implicit floating
point contraction. Rebuild on the intended machine. The tested kernel
uses POPCNT and scalar FMA. T-MAC performs two scalar nibble lookups
and a subtraction per group. Its table layout supports byte shuffles,
but this module does not emit a packed shuffle in the dot loop.
No vectorized matrix throughput or learned retrieval claim follows.

Use private, immutable, local regular files. Keep them unchanged until exit. A mapping can fault if the underlying file is truncated. Caller supplies integrity checks for a search index and its query. The stock file reader may trap on inaccessible or oversized files.

* ./kernel search BANK QUERY reads a row-major array of 1 through 100000 fingerprints, each 1280 bytes. The bank is mapped read-only. QUERY is one fingerprint. Output is up to 50 lines of zero-based row ID and Hamming distance, ordered by distance then ID.
* ./kernel gemv MATRIX PIN INPUT takes the trusted lowercase SHA-256 of MATRIX as PIN. Two little-endian uint16 values give rows (1 to 2048) and columns (4 to 6144, multiple of four). Row-major groups of four weights each occupy one byte. Lane i uses bit i for positive and bit i+4 for negative. Both clear means zero. Both set is invalid. INPUT has one signed byte per column in [-31,31]. Output is one signed integer per row. Invalid digest, shape, masks, activation range or length returns 65 before output. This compact format is separate from the earlier five-trit format. The test converts full 20-trit groups and checks all 243 valid input byte values.
* ./kernel test fixture.bin checks deterministic small cases. ./kernel bench fixture.bin runs the full synthetic workload. Both require the pinned four-byte smoke matrix.

