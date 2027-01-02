# SPDX-License-Identifier: Apache-2.0
module suite
import "std.media"
import "std.formats"

fn main() -> Int effect[Io]
  let a = fs_read_bytes(cli_arg(2))
  let op = cli_arg(1)
  let mut out = hex""
  if str_eq(op, "crc")
    out = le(crc(a), 4)
  end
  if str_eq(op, "gzip")
    out = zip_stream(a, true)
  end
  if str_eq(op, "gunzip")
    out = unzip_stream(a, true)
  end
  if str_eq(op, "zlib")
    out = zip_stream(a, false)
  end
  if str_eq(op, "inflate")
    out = inflate(a)
  end
  if str_eq(op, "png")
    out = png_encode(a, 7, 5, 3)
  end
  if str_eq(op, "unpng")
    out = png_decode(a)
  end
  if str_eq(op, "png4")
    out = png_encode(a, 7, 5, 4)
  end
  if str_eq(op, "qoi")
    out = qoi_encode(a, 7, 5, 3)
  end
  if str_eq(op, "unqoi")
    out = qoi_decode(a)
  end
  if str_eq(op, "qoi4")
    out = qoi_encode(a, 7, 5, 4)
  end
  if str_eq(op, "bmp")
    out = bmp_encode(a, 7, 5)
  end
  if str_eq(op, "unbmp")
    out = bmp_decode(a)
  end
  if str_eq(op, "ppm")
    out = ppm_encode(a, 7, 5)
  end
  if str_eq(op, "unppm")
    out = ppm_decode(a)
  end
  if str_eq(op, "jpeg")
    out = jpeg_gray8(a)
  end
  if str_eq(op, "wav1")
    out = wav_encode(a, 16000, 1, 1, false)
  end
  if str_eq(op, "wav2")
    out = wav_encode(a, 16000, 1, 2, false)
  end
  if str_eq(op, "wav3")
    out = wav_encode(a, 16000, 1, 3, false)
  end
  if str_eq(op, "wav4")
    out = wav_encode(a, 16000, 1, 4, false)
  end
  if str_eq(op, "wav5")
    out = wav_encode(a, 16000, 1, 4, true)
  end
  if str_eq(op, "unwav")
    out = wav_decode(a)
  end
  if str_eq(op, "mp3")
    out = mp3_zero(a)
  end
  if str_eq(op, "imdct")
    out = imdct36(a)
  end
  if str_eq(op, "huff")
    out = huff1(a, 0)
  end
  if str_eq(op, "rate")
    out = resample(a, 8000, 16000)
  end
  if str_eq(op, "vad")
    out = oct(vad20(a, 16000, 400))
  end
  if str_eq(op, "mp4")
    out = mp4_mux(a, 8, 8, true)
  end
  if str_eq(op, "raw")
    out = mp4_mux(a, 7, 5, false)
  end
  if str_eq(op, "unmp4")
    out = mp4_demux(a)
  end
  if str_eq(op, "mkv")
    out = mkv_frame(a, 8, 8)
  end
  if str_eq(op, "unmkv")
    out = mkv_get(a)
  end
  if str_eq(op, "tar")
    out = tar_write(hex"646174612e62696e", a)
  end
  if str_eq(op, "untar")
    out = tar_read(a)
  end
  if str_eq(op, "csv")
    out = csv_emit(csv_parse(a, 44), 44)
  end
  if str_eq(op, "tsv")
    out = csv_emit(csv_parse(a, 9), 9)
  end
  if str_eq(op, "toml")
    out = toml_emit(toml_parse(a))
  end
  if str_eq(op, "hybrid")
    out = mp3_hybrid(a)
  end
  if str_eq(op, "index")
    out = mp3_index(a)
  end
  if str_eq(op, "deflate")
    out = compress(a)
  end
  if str_eq(op, "webm")
    out = webm_frame(a, 16, 16)
  end
  if len(out) == 0
    return exit_code(65)
  end
  assert fs_write_atomic(cli_arg(3), out)
  return exit_code(0)
end
