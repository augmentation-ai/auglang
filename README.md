# AugLang 3.0.1

[![AugLang v3.0.1](https://img.shields.io/badge/AugLang-v3.0.1-1967ac.svg)](https://github.com/augmentation-ai/auglang/releases/tag/v3.0.1)
[![Hugging Face](https://img.shields.io/badge/Hugging%20Face-AugmentationAI%2Fauglang-ffcc4d.svg)](https://huggingface.co/AugmentationAI/auglang)
[![PLDB](https://img.shields.io/badge/PLDB-Listed-1967ac.svg)](https://pldb.io/concepts/auglang.html)
[![Freshcode](https://img.shields.io/badge/Freshcode-Listed-1967ac.svg)](https://freshcode.club/projects/auglang)
[![DevHunt](https://img.shields.io/badge/DevHunt-Listed-1967ac.svg)](https://devhunt.org/tool/augmem-auglang-augur)

> **If you like zero-bloat native toolchains, please star this repo!** A single star helps independent systems tooling reach more engineers.
>
> **Explore the full open-source stack:** [Augur](https://github.com/augmentation-ai/Augur) (`205 KB` CPU AI runtime) | [AugMem](https://github.com/augmentation-ai/augmem) (zero-LLM persistent memory & MCP) | [VPQN](https://github.com/augmentation-ai/VPQN) (post-quantum device mesh) | [AugNet](https://github.com/augmentation-ai/augnet) (overlay preview) | [Release Dossier](https://augmentationai.com/news/auglang-v3-0-0-and-sovereign-stack/)

AugLang checks types, effects, and linear ownership before building native
executables with zero runtime dependencies. This Linux x86-64 distribution
includes stripped compiler binaries, an independent native compiler for a
smaller subset, 36 standard library modules, runnable examples, media codecs,
and reproducible benchmark inputs.

[Install and quickstart](docs/GETTING-STARTED.md) |
[Language guide](docs/LANGUAGE-GUIDE.md) |
[Core specification](SPEC.md) |
[Library reference](docs/STDLIB-REFERENCE.md) |
[Part 11 & hardening](docs/PART11-AND-HARDENING.md) |
[Porting](docs/PORTING-GUIDE.md)

```aug
module demo

fn twice(x: Int) -> Int effect[Pure]
  return x * 2
end

fn main() -> Int effect[Pure]
  return twice(21)
end

test "double" effect[Pure]
  assert twice(21) == 42
  assert main() == 42
end
```

Save as `demo.aug`, run `auglang test demo.aug`, then
`auglang run demo.aug --fn main`. Change the multiplier to `3` and rerun
`auglang test demo.aug` to see the type/test failure before compiling.

## Download & 10-Second Quickstart (Linux x86-64)

```sh
set -eu
curl -fsSLO https://github.com/augmentation-ai/auglang/releases/download/v3.0.0/auglang-3.0.0-linux-x86_64.tar.gz
curl -fsSLO https://github.com/augmentation-ai/auglang/releases/download/v3.0.0/auglang-3.0.0-linux-x86_64.tar.gz.sha256
sha256sum --strict -c auglang-3.0.0-linux-x86_64.tar.gz.sha256
tar -xzf auglang-3.0.0-linux-x86_64.tar.gz
cd auglang-3.0.0
sha256sum --strict --quiet -c SHA256SUMS
./bin/auglang build stdlib/collections.aug --backend x64-elf --opt 3 -o direct && ./direct
```

## Conformance & Codec Benchmarks (Pure AugLang)
- **`680/680`** official BurntSushi TOML corpus (`205` valid / `475` invalid / `0` failures).
- **`6/6`** MP3 fixtures decoded to exact sample counts; JPEG round-trip byte-identical to ImageMagick.
- **`>3,750x`** `O(1)` `str_byte` indexing speedup in Part 11 (`3 MiB` byte scan: `4 ms` vs `>15,000 ms`).
- **`3.463 MiB`** combined size for the entire `32`-binary Sovereign Stack (dual-umask `022 == 077` reproducible).

## Verified Pure-AugLang Production Workloads

All workloads below compile from Pure-AugLang with deterministic scripted
tools and zero Python runtime, zero C shims, and zero model-organized memory.
Offline-sealed and alpha items are labeled honestly.

| Workload | Status | Footprint | Verified Result |
|---|---|---|---|
| **AugMem (`augmemd`)** | Offline-sealed (`v0.6.0` candidate; hosted `v0.5.4` live) | `358,312` B binary | `100,000` records (`176.47 MB`) in `28.2 MiB` RSS; `1.24 ms` p50 repeat recall (`797 req/s`); `4 KiB` surgical turn micro-packer; `7.8 us/query` grounding diff; zero-loss `SIGKILL` recovery. |
| **Augur CPU inference** | `Augur v0.6.2` live release + offline-sealed `205 KB` engine | `205 KB` libc-only AVX2 (`544 KB` 7-binary suite) | Runs real 5-9 GB GGUFs (`Nemotron-3.5-Bolt-E4B`, `LFM2.5-8B-A1B`, `LFM2.5-24B-A2B` MoE) on a 15 GB laptop CPU (zero GPU, Python, or C++), `14.22x` 2-bit Walsh-Hadamard KV cache, `320 KB` on-CPU LoRA trainer. |
| **AugNet / VPQN** | `augnet v0.2.0-alpha` / `VPQN v0.3.0` (`5` OS/arch binaries) | `38,780` B deterministic tarball (`augnet`) | Clean-room P2P overlay preview (`MAINNET_ENABLED=false`, pre-external-audit); self-hosted post-quantum private device mesh (`VPQN`, pre-external-audit). |
| **Android 15+ `16 KiB` JNI / zero-libc** | Offline-sealed (pre-device) | `14/14` ARM64 `.so` payloads (`Phase 6`) | Static `readelf -hlW` audit: `AArch64`, `PT_LOAD p_align=0x4000`, `0 PT_INTERP`, `0 DT_NEEDED`, non-exec `GNU_STACK`; real-device verification pending. |
| **32-binary Sovereign Stack** | Offline-sealed (Part 11) | `3,631,320` B (`3.463 MiB`) total | `32/32` dual-umask `022 == 077` reproducible, `PIE + NX + Full RELRO (BIND_NOW) + canary + FORTIFY + RPATH=0 + SIGPIPE=IGN`. |

## Compiler Tracks & Hardening (Honest Matrix)

This public repository preserves the `auglang 3.0.0` split-moat binary
(`bin/auglang`, SHA-256 `ec69695c...`) so all documented `stdlib/collections.aug`
commands keep working with zero regressions. Separately, the offline-sealed
**Part 11 hardened compiler build** (`cd3415d3...`, `32,402,688` B) adds
default C11 `BIND_NOW` / `_FORTIFY_SOURCE=2` / `SIGPIPE=IGN`, `16 KiB`
`arm64-elf` fixes, `stage2 == stage3` self-hosting, and an `O(1)`
generation-checked string-length cache (`3 MiB` `str_byte` scan: `4 ms`
vs `>15,000 ms` timeout, **`>3,750x`** speedup; `115/115` tests).

Part 11 is **not** swapped into `bin/auglang` in this release because it currently
reports version `2.1.0` and does not yet compile `Result(Int, Str)` on the
direct `x64-elf` backend (which public `v3.0.0` supports via `bin/libexec/values`).
See [docs/PART11-AND-HARDENING.md](docs/PART11-AND-HARDENING.md) for the full
comparison and SHA-256 digests.

## 10-Second Verify Commands

Run from the extracted repository root (Linux x86-64, no admin or network):

```sh
# 1. Verify integrity of every distributed file
sha256sum --strict --quiet -c SHA256SUMS

# 2. Check compiler version and compile stdlib/collections.aug on both backends
bin/auglang --version
bin/auglang build stdlib/collections.aug --backend x64-elf --opt 3 -o direct
bin/auglang build stdlib/collections.aug --backend c11 --opt 3 -o hosted
./direct
./hosted

# 3. Inspect ELF hardening headers and library dependencies
readelf -h -l -d hosted | grep -E 'Type:|GNU_STACK|GNU_RELRO|BIND_NOW|NEEDED|RPATH'
```

Both `./direct` and `./hosted` print `42`. Keep `bin/libexec/` beside
`bin/auglang`. C11 builds require a host C compiler and binutils; direct
`x64-elf` builds emit standalone ELF executables.

## What You Can Run

- Build [the collection example](stdlib/collections.aug) with either
  backend. Its vector and map tests exercise stored functions, collisions,
  updates, and error propagation.
- Decode [images and audio](docs/MEDIA-AND-FORMATS.md), read container
  metadata, or parse TOML (`680/680` corpus).
- Compare [native compiler and vector examples](docs/NATIVE-CLI-AND-VECTORS.md).
  The independent compiler and the main command support different inputs.
- Review [architecture and benchmark samples](docs/ARCHITECTURE-AND-BENCHMARKS.md)
  before choosing a backend.

## Performance and Limits

In [seven paired runs](docs/ARCHITECTURE-AND-BENCHMARKS.md), the direct
backend scanned a generated stream in a median `1 ms` vs `26 ms` for Rust.
The optimizer recognizes the generator and classifier together and advances
32 states per block; this result measures that specific loop, not general
file parsing or network services. On `Dot` (`85 ms`) and `Sort` (`46 ms`),
C11 trailed the direct backend. Direct collection builds use verified baseline
IR even at optimization level 3.

## Distribution

This public package contains binaries, standard library source, examples, and
documentation under [Apache-2.0](LICENSE). See [NOTICE](NOTICE) for
attributions. Compiler implementation sources are distributed separately.
Read [contribution terms](CONTRIBUTING.md), [governance](GOVERNANCE.md),
[security reporting](SECURITY.md), and [trademarks](TRADEMARKS.md).

---

**Enjoying AugLang?** Please **star this repository** and share a benchmark or
issue if you try it out! Also check out our sister repos:
[Augur](https://github.com/augmentation-ai/Augur) |
[AugMem](https://github.com/augmentation-ai/augmem) ([Live Demo MP4](https://github.com/augmentation-ai/augmem/releases/download/v0.1.0/augmem-v0.1.0-live-hub-demo.mp4)) |
[VPQN](https://github.com/augmentation-ai/VPQN) |
[AugNet](https://github.com/augmentation-ai/augnet).
