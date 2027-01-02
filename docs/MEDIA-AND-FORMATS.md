# AugLang media and format modules

Apache-2.0. These modules target the native Linux C11 backend and use
the existing checked byte views and standard file operations. All codec,
compression, parsing, sample conversion and container logic is AugLang.
No media library, external codec executable or custom C implementation
is used by the compiled programs. The test tools are independent readers
and writers.

## Use

Import `std.media` or the individual
`std.media.image`, `std.media.jpeg`, `std.media.audio` and
`std.media.video` modules. Import `std.formats` for compression,
archives and structured text. The common byte operations come from
`std.binary` and `std.deflate`.

```aug
module preview
import std.media

fn main() -> Int effect[Io]
  let rgb = hex"ff000000ff00"
  let png = png_encode(rgb, 2, 1, 3)
  assert view_equal(png_decode(png), rgb)
  assert fs_write_atomic(cli_arg(1), png)
  return exit_code(0)
end
```

Save the snippet as preview.aug in disposable storage. Run
`auglang build preview.aug -o preview` and `./preview sample.png`.
The sample writes the named output. The larger examples/media/codec.aug driver
accepts an operation, input path and output path. Its image encoders
expect packed 7 by 5 RGB or RGBA fixtures. Pass actual dimensions to the
library in applications.

Most top-level decoders signal rejection with empty Bytes. Empty payloads
therefore cannot be distinguished from errors. The test driver exits 65
on an empty result. Check results before replacing any file. These are
bounded in-memory implementations. Small input limits and repeated
concatenation make them unsuitable for large assets. Treat low-level
helpers as internal operations with validated inputs.

## Format contract

| Functions | Accepted data and limits |
|---|---|
| `png_encode`, `png_decode` | Noninterlaced RGB8 and RGBA8. Top-down rows, no padding, CRC-32 per chunk, zlib Adler-32, all five filter predictors. Encoder selects row number modulo five. Decoder combines IDAT data. No palettes, color management or transparency-key expansion. |
| `qoi_encode`, `qoi_decode` | Three or four channels. Encoder uses explicit pixel opcodes. Decoder also handles run, index, diff and luma operations. |
| `bmp_encode`, `bmp_decode`, `ppm_encode`, `ppm_decode` | Bottom-up uncompressed 24-bit BMP with 40-byte DIB and row padding. Binary P6 with canonical LF header, one space between dimensions, max value 255. |
| `jpeg_gray8` | One 8 by 8 grayscale baseline block, component 1, quantization and Huffman table zero, separate DHT segments, DC and EOB only. Uses the exact constant-block inverse transform. Rejects AC content, color, progressive scans and other geometries. |
| `wav_encode`, `wav_decode` | RIFF WAVE little-endian PCM widths 1 to 4 bytes or IEEE f32. 1 to 8 channels, up to 384 kHz and 16 MiB. Decoding returns validated packed samples, without conversion or normalization. |
| `resample`, `vad20` | Mono signed 16-bit little-endian. Linear interpolation with last sample held, at most 8192 output samples. One 20 ms RMS threshold decision returns 1 for activity, 0 below threshold and -1 for a bad frame. Noise can trigger activity. |
| `mp3_index` | Untagged MPEG-1 Layer III frames without CRC or free bitrate. Nine bytes per record, little-endian offset u32, length u16, channel mode u8 and main data backpointer u16. |
| `mp3_zero` | Signed 16-bit mono silence for up to 32 frames with empty granules, long windows and zero scale-factor compression. A real tone is rejected by this entry point. |
| `huff1`, `imdct36`, `mp3_hybrid` | Signed pair decoding for codebook 1. Long-window transform of 18 signed values to 36. Hybrid probe returns the first subband in Q12 for one coded pair in the first mono granule, gain 210, no scalefactors or backpointer. General MP3 playback needs additional tables, reservoir handling, requantization, stereo processing, overlap and synthesis. |
| `split_frames`, `mp4_mux`, `mp4_demux` | Single video track, 25 frames/s, 32-bit box sizes and offsets, one contiguous chunk, 1 to 256 samples. RGB24 or concatenated SOI/EOI JPEG frames. The raw sample entry uses QuickTime conventions. Mux input at most 1 MiB. Demux returns the contiguous payload. No fragmented files or audio tracks. |
| `ebml`, `ebml_get`, `mkv_frame`, `webm_frame`, `mkv_get` | Finite EBML sizes. Single keyframe MJPEG in Matroska or supplied VP9 in WebM. First track only. Extraction selects the last matching cluster and un-laced SimpleBlock. No VP9 encoding. |
| `compress`, `inflate`, `zip_stream`, `unzip_stream` | RFC 1951 stored and fixed Huffman output with distance-one run matching. Stored, fixed and dynamic input. Select gzip with true and zlib with false. One gzip member, optional header fields, footer checks. No dictionary. For symmetric use keep uncompressed data at most 8192 bytes and streams at most 65536 bytes, up to 16 blocks. |
| `tar_write`, `tar_read` | Single regular POSIX USTAR member, simple printable basename, up to 16 MiB. Header checksum, padding and terminator checks. Reading returns data and never extracts to disk. |
| `csv_parse`, `csv_emit` | UTF-8 comma or tab fields, CRLF or LF input, quoted newlines, doubled quotes, equal row widths. Canonical output quotes every field and uses CRLF. Records use a little-endian u16 length per field and FFFF per row. |
| `toml_parse`, `toml_emit` | TOML 1.0 subset. Bare keys, single-level sections, comments, one-line basic or literal strings with common escapes, booleans, checked integer bases, floats, date/time tokens and nested one-line arrays. Excludes dotted and quoted keys, multiline and Unicode escapes, inline tables and arrays of tables. Canonical spacing drops comments. |

Image dimensions must be positive, each at most 1024, with up to 6144
uncompressed bytes. Text parsers accept up to 8192 bytes. TOML records
carry a one-byte kind, one-byte key length, two-byte little-endian value
length and the key and value lexemes. Tags 0 through 6 denote section,
boolean, string, integer, float, array and calendar. The emitter validates
its output by parsing it again.

## Hardware boundary
Files in this section are under `examples/media/`.

hardware.h describes an optional host-supplied interface using process-local
integer handles. hardware.aug is generated with bindgen. No provider is linked.
A host can open a VAAPI, NVENC or MediaCodec session for H.264 or AV1, import
a resource, submit, receive into a registered buffer, present, wait for the
fence and release resources. Enforce C int range at the boundary. The host
owns capability discovery, format conversion and synchronization.

`framebuffer(w,h,pitch,capacity)` validates a 256-byte-aligned RGBA8 row
pitch. The 24-byte descriptor contains width, height, pitch, required bytes,
dispatch X and dispatch Y as little-endian u32. Bind distinct sampled and
storage images to group/set 0 bindings 0 and 1, then dispatch X by Y by 1
workgroups of 8 by 8. The Vulkan host must transition the input to shader
read and the output to general layout, then synchronize before display.
The supplied framebuffer.comp passed offline validation in the module tests. framebuffer.wgsl is
the matching source contract. No GPU execution or driver integration
is claimed.

## Additional modules in 3.0.0

The table above describes the registered modules. The additional
files in stdlib use sibling imports. Copy the .aug files into a
fresh directory beside your program and import color, layer3 or
semantic by name. Use the C11 backend. Keep the module files together.

- color exposes jpeg_color(rgb,w,h,sub,ri) for packed RGB8. Set sub to
  1 for 4:4:4 or 2 for 4:2:0. ri sets the MCU restart interval, zero
  disables restarts. jpeg_rgb accepts one interleaved baseline YCbCr
  scan with 8-bit quantizers, at most 65536 pixels and 1 MiB encoded.
  It expands chroma with nearest neighbors. Progressive and CMYK inputs
  are outside this profile. Fixed quantizers and canonical Huffman
  segments came from an ImageMagick gradient at quality 91.
- layer3 exposes mp3_pcm on Bytes. It returns interleaved signed
  little-endian 16-bit samples, or empty on failure. MPEG-1 Layer III
  supports mono and two channels at 32, 44.1 or 48 kHz, bitrate indices
  1 through 14. Limit the clip to 32768 encoded frame bytes. Include
  the reservoir history. Decoding includes delay and padding. Free
  format, CRC-protected frames and MPEG-2 are outside this profile.
  Across six nonzero fixtures, counts matched untrimmed FFmpeg output
  and absolute error never exceeded one PCM unit. The reference and
  decoder share normative table data.
- document exposes toml_document and toml_render for syntax retention.
  semantic exposes toml_tree and toml_encode for typed values. The
  TOML 1.0 selection at toml-test b54f9ffc passed all 205 valid and
  475 invalid cases. The tests check typed references and round trips.
  Input and nesting remain bounded. No TOML 1.1 claim is made.

For the table provenance in NOTICE, the FFmpeg binary digest was
0d709a0bed1a43f24cd2c420878c63afea4580671b6949ad19ed124572f3bc3d.
Length and symbol sequences occupy 1378 bytes each at offsets
145292192 and 145290784. Window coefficients occupy 1028 bytes at
145293728. The input corpus is external.

## Vulkan validation

With glslc and SPIR-V Tools installed, run from the release root.

```sh
glslc --target-env=vulkan1.1 examples/media/framebuffer.comp -o frame.spv
spirv-val --target-env=vulkan1.1 frame.spv
```

The earlier validated SPIR-V digest was
f2a27f25f234e4d9b79c76bb8521fa7ee2c63b054c7634ce9f78526f719d6cdf.
Compiler versions can change the bytes. This package supplies shader
source. Validation does not establish device execution.
