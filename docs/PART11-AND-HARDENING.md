# AugLang v3.0.0 & Part 11 Hardening Summary

This document records the verified engineering status across the public
`auglang 3.0.0` split-moat binary distribution and the separately verified
offline-sealed **Part 11** hardened compiler build. Compiler implementation
sources remain distributed separately.

## Two-Track Comparison (Honest Matrix)

| Capability | Public `bin/auglang` (`v3.0.0`) | Offline-Sealed Part 11 Build |
|---|---|---|
| Binary SHA-256 (stripped, Linux x86-64) | `ec69695c3101224008d589f0ad83d0d5907b2b5b33a56759bcb728580b7f7f1c` (`32,419,768` B) | `cd3415d37d8d55addbb8cb2859a9428ef944a7ee77148d82ca22c1a2d38cffe5` (`32,402,688` B) |
| `--version` output | `auglang 3.0.0` | `auglang 2.1.0` |
| `stdlib/collections.aug` (`--backend x64-elf`) | PASS (prints `42`) | Not yet supported (`Result(Int, Str)`) |
| `stdlib/collections.aug` (`--backend c11`) | PASS (prints `42`) | Not tested in this public pack |
| Default C11 hardening | PIE, NX, `GNU_RELRO` (Partial), `libc.so.6` | PIE, NX, Full RELRO (`BIND_NOW`), stack canary, `-D_FORTIFY_SOURCE=2`, zero-init, `SIGPIPE=IGN`, `RPATH=0` |
| Direct zero-libc `arm64-elf` (`16 KiB` `p_align=0x4000`) | Minimal subset (no `Result`) | Verified (`0 PT_INTERP`, `0 DT_NEEDED`, strict `W^X`, `GNU_STACK RW`, `.note.auglang`) |
| `O(1)` `str_byte` generation-checked cache | Not included | Included (`3 MiB` scan: `4 ms` vs `>15,000 ms`, `>3,750x`) |
| Reproducible `stage2 == stage3` self-hosting | Distributed separately | Verified (`d0f35db977d570e647188be252594312008955d42d6278d5a94689cb09a3459b`) |
| Dual-umask `022 == 077` reproducibility | Verified | Verified (`32/32` Sovereign Stack binaries) |

Because Part 11 currently prints `auglang 2.1.0` and does not yet include
`v3.0.0`'s `Result(Int, Str)` lowering on `x64-elf`, this PR keeps
`bin/auglang` pinned to `v3.0.0` (`ec69695c...`) to preserve zero regression.

## Part 11 `O(1)` String-Scan Benchmark (`--opt 2`)

Previously, byte-by-byte scans via `str_byte(s, i)` repeated `strlen(s)` per
index (`O(N^2)`). Part 11 adds a 4-slot thread-local `(ptr, free_gen)` cache
invalidated in `O(1)` on arena block frees, plus bounded `memchr` slicing.

| Input | Bytes | Master-10 C11 | Part 11 C11 | Part 11 `x64-elf` | Speedup |
|---|---:|---:|---:|---:|---:|
| `64K` | `65,536` | `35 ms` | `0 ms` | `0 ms` | `>35x` |
| `128K` | `131,072` | `135 ms` | `0 ms` | `0 ms` | `>135x` |
| `256K` | `262,144` | `696 ms` | `0 ms` | `0 ms` | `>696x` |
| `512K` | `524,288` | `2,833 ms` | `0 ms` | `0 ms` | `>2,833x` |
| `3M` | `3,145,728` | `>15,000 ms` (timeout) | `4 ms` (median `7 ms`) | `3 ms` (median `6 ms`) | `>3,750x` |

Part 11 verification summary: `115/115` tests passed (`98/98` IR & codegen,
`1/1` three-stage bootstrap, `2/2` self-host end-to-end, `1/1` C11 cache
safety and invalidation, `13/13` apply/rollback rehearsal).

## Offline-Sealed Sovereign Stack (32 Binaries)

- Combined disk footprint: `3,631,320` B (`3.463 MiB`) across `32` Pure-AugLang binaries.
- Hardening matrix: `32/32` PASS (`dual_umask=PASS`, `PIE=YES`, `NX=YES(RW)`,
  `RELRO=FULL(BIND_NOW)`, `CANARY=YES`, `FORTIFY=YES`, `RPATH=0`,
  `UNSAFE_C_SYMS=0`, `SIGPIPE_IMMUNE=YES`).
- Zero-libc SBOM verification: `32/32` PASS.
- Key workload pins:
  - `AugMem` (`augmemd`): `358,312` B, `100,000` records in `28.2 MiB` RSS,
    `1.24 ms` p50 repeat recall (`797 req/s`), `70/70` parity, `SIGKILL` recovery.
  - `Augur`: `205 KB` libc-only AVX2 CPU inference binary running real 5-9 GB GGUFs.
  - `AugNet`: `v0.2.0-auglang-alpha` clean-room Apache-2.0 preview (`38,780` B
    deterministic tarball, `MAINNET_ENABLED=false`, pre-external-audit).

## Honest Boundaries

- `arm64-elf` `16 KiB` outputs are statically audited with `readelf -hlW` on
  Linux x86-64 (`AArch64`, `p_align=0x4000`, `0 PT_INTERP`, `0 DT_NEEDED`,
  strict `W^X`); real-device Android verification is a separate release gate.
- `AugNet` remains testnet-only (`MAINNET_ENABLED=false`) until independent
  external security audit completes.
- An existing `x64-elf` runtime parity issue remains open (out-of-bounds
  string byte read returns `0` vs C11 `-1`).
- All tooling and memory operations use deterministic scripted tools only;
  no model curates or organizes memory.
