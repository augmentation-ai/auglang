# SPDX-License-Identifier: Apache-2.0
module video
import "std.deflate"

fn box4(id: Bytes, payload: Bytes) -> Bytes effect[Pure]
  if len(id) != 4 || len(payload) > 16777216
    return hex""
  end
  return cat(be(len(payload) + 8, 4), cat(id, payload))
end

fn locate(a: Bytes, id: Bytes) -> Int effect[Pure]
  if len(a) > 16777216
    return -1
  end
  let mut p = 0
  let mut pos = -1
  let mut count = 0
  while p < len(a)
    let n = rb(a, p, 4)
    if n < 8 || n > len(a) - p || count >= 256
      return -1
    end
    if view_equal(take(a, p + 4, 4), id)
      if pos >= 0
        return -1
      end
      pos = p
    end
    p = p + n
    count = count + 1
  end
  return pos
end

fn unpack_box(a: Bytes, id: Bytes) -> Bytes effect[Pure]
  let pos = locate(a, id)
  if pos < 0
    return hex""
  end
  return take(a, pos + 8, rb(a, pos, 4) - 8)
end

fn split_frames(a: Bytes, w: Int, h: Int, jpeg: Bool) -> Bytes effect[Pure]
  if len(a) > 1048576 || w <= 0 || w > 4096 || h <= 0 || h > 4096
    return hex""
  end
  let mut pos = 0
  let mut sizes = hex""
  while pos < len(a)
    if len(sizes) >= 1024
      return hex""
    end
    let mut n = 3 * w * h
    if jpeg
      if rb(a, pos, 2) != 65496
        return hex""
      end
      let mut e = pos + 2
      while e + 1 < len(a) && rb(a, e, 2) != 65497
        e = e + 1
      end
      n = e + 2 - pos
    end
    if n > len(a) - pos
      return hex""
    end
    sizes = cat(sizes, be(n, 4))
    pos = pos + n
  end
  return sizes
end

fn mp4_mux(a: Bytes, w: Int, h: Int, jpeg: Bool) -> Bytes effect[Pure]
  let sizes = split_frames(a, w, h, jpeg)
  if len(sizes) == 0
    return hex""
  end
  let count = len(sizes) / 4
  let matrix = hex"000100000000000000000000000000000001000000000000000000000000000040000000"
  let timebase = cat(zeros(12), cat(be(25, 4), be(count, 4)))
  let mvhd = box4(hex"6d766864", cat(timebase, cat(hex"000100000100", cat(zeros(10), cat(matrix, cat(zeros(24), be(2, 4)))))))
  let tk = cat(be(7, 4), cat(zeros(8), cat(be(1, 4), cat(zeros(4), be(count, 4)))))
  let tkhd = box4(hex"746b6864", cat(tk, cat(zeros(16), cat(matrix, cat(be(w * 65536, 4), be(h * 65536, 4))))))
  let mdhd = box4(hex"6d646864", cat(timebase, hex"55c40000"))
  let handler = box4(hex"68646c72", cat(zeros(8), cat(hex"76696465", zeros(13))))
  let local = box4(hex"75726c20", be(1, 4))
  let dinf = box4(hex"64696e66", box4(hex"64726566", cat(be(1, 8), local)))
  let vmhd = box4(hex"766d6864", cat(be(1, 4), zeros(8)))
  let mut codec = hex"72617720"
  if jpeg
    codec = hex"6a706567"
  end
  let visual = cat(cat(be(1, 8), zeros(16)), cat(be(w, 2), be(h, 2)))
  let desc = box4(codec, cat(visual, cat(hex"0048000000480000000000000001", cat(zeros(32), hex"0018ffff"))))
  let stsd = box4(hex"73747364", cat(be(1, 8), desc))
  let stts = box4(hex"73747473", cat(be(1, 8), cat(be(count, 4), be(1, 4))))
  let stsc = box4(hex"73747363", cat(be(1, 8), cat(be(1, 4), cat(be(count, 4), be(1, 4)))))
  let stsz = box4(hex"7374737a", cat(zeros(8), cat(be(count, 4), sizes)))
  let ft = box4(hex"66747970", cat(hex"69736f6d", cat(be(512, 4), hex"69736f6d69736f326d703431")))
  let stco = box4(hex"7374636f", cat(be(1, 8), be(len(ft) + 8, 4)))
  let stbl = box4(hex"7374626c", cat(stsd, cat(stts, cat(stsc, cat(stsz, stco)))))
  let minf = box4(hex"6d696e66", cat(vmhd, cat(dinf, stbl)))
  let mdia = box4(hex"6d646961", cat(mdhd, cat(handler, minf)))
  return cat(ft, cat(box4(hex"6d646174", a), box4(hex"6d6f6f76", cat(mvhd, box4(hex"7472616b", cat(tkhd, mdia))))))
end

fn mp4_demux(a: Bytes) -> Bytes effect[Pure]
  if locate(a, hex"66747970") != 0 || len(unpack_box(a, hex"66747970")) < 8
    return hex""
  end
  let data = unpack_box(a, hex"6d646174")
  let moov = unpack_box(a, hex"6d6f6f76")
  let trak = unpack_box(moov, hex"7472616b")
  let mdia = unpack_box(trak, hex"6d646961")
  let stbl = unpack_box(unpack_box(mdia, hex"6d696e66"), hex"7374626c")
  let sizes = unpack_box(stbl, hex"7374737a")
  let off = unpack_box(stbl, hex"7374636f")
  let count = rb(sizes, 8, 4)
  if count < 1 || count > 256 || len(off) != 12 || rb(off, 4, 4) != 1 || rb(off, 8, 4) != locate(a, hex"6d646174") + 8
    return hex""
  end
  let mapping = unpack_box(stbl, hex"73747363")
  let times = unpack_box(stbl, hex"73747473")
  if len(mapping) != 20 || rb(mapping, 4, 4) != 1 || rb(mapping, 8, 4) != 1 || rb(mapping, 12, 4) != count || rb(mapping, 16, 4) != 1
    return hex""
  end
  if len(times) != 16 || rb(times, 4, 4) != 1 || rb(times, 8, 4) != count || rb(times, 12, 4) < 1
    return hex""
  end
  let mut n = rb(sizes, 4, 4) * count
  if n == 0
    if len(sizes) != 12 + 4 * count
      return hex""
    end
    let mut j = 0
    while j < count
      let size = rb(sizes, 12 + 4 * j, 4)
      if size < 1
        return hex""
      end
      n = n + size
      j = j + 1
    end
  end
  if n != len(data) || len(unpack_box(stbl, hex"73747364")) < 16
    return hex""
  end
  return data
end

fn vint_width(b: Int) -> Int effect[Pure]
  let mut n = 1
  let mut mask = 128
  while mask > 0 && b < mask
    n = n + 1
    mask = mask / 2
  end
  return n
end

fn ebml(id: Bytes, payload: Bytes) -> Bytes effect[Pure]
  if len(id) < 1 || len(id) > 4 || vint_width(id[0]) != len(id) || len(payload) > 16777216
    return hex""
  end
  let mut n = 1
  let mut mark = 128
  while mark - 1 <= len(payload)
    mark = mark * 128
    n = n + 1
  end
  return cat(id, cat(be(mark + len(payload), n), payload))
end

fn ebml_get(a: Bytes, id: Bytes) -> Bytes effect[Pure]
  let mut i = 0
  let mut out = hex""
  let mut seen = 0
  while i < len(a)
    let iw = vint_width(a[i])
    if iw > 4 || i + iw >= len(a) || seen >= 512
      return hex""
    end
    let w = vint_width(a[i + iw])
    if w > 8 || i + iw + w > len(a)
      return hex""
    end
    let mut n = a[i + iw] % powtwo(8 - w)
    let mut j = 1
    while j < w
      n = n * 256 + a[i + iw + j]
      j = j + 1
    end
    let start = i + iw + w
    if n > len(a) - start || n == powtwo(7 * w) - 1
      return hex""
    end
    if view_equal(take(a, i, iw), id)
      out = take(a, start, n)
    end
    seen = seen + 1
    i = start + n
  end
  return out
end

fn container_frame(frame: Bytes, w: Int, h: Int, web: Bool) -> Bytes effect[Pure]
  if len(frame) < 4 || len(frame) > 1048576 || !web && (rb(frame, 0, 2) != 65496 || rb(frame, len(frame) - 2, 2) != 65497) || w < 1 || h < 1 || w > 65535 || h > 65535
    return hex""
  end
  let mut doc = hex"6d6174726f736b61"
  let mut codec = hex"565f4d4a504547"
  if web
    doc = hex"7765626d"
    codec = hex"565f565039"
  end
  let head = ebml(hex"1a45dfa3", cat(hex"4286810142f7810142f2810442f38108", cat(ebml(hex"4282", doc), hex"4287810442858102")))
  let info = ebml(hex"1549a966", cat(hex"2ad7b1830f4240", cat(ebml(hex"4d80", hex"4175674c616e67"), ebml(hex"5741", hex"4175674c616e67"))))
  let video = ebml(hex"e0", cat(ebml(hex"b0", be(w, 2)), ebml(hex"ba", be(h, 2))))
  let tracks = ebml(hex"1654ae6b", ebml(hex"ae", cat(hex"d7810173c58101838101", cat(ebml(hex"86", codec), video))))
  let cluster = ebml(hex"1f43b675", cat(hex"e78100", ebml(hex"a3", cat(hex"81000080", frame))))
  return cat(head, ebml(hex"18538067", cat(info, cat(tracks, cluster))))
end

fn mkv_get(a: Bytes) -> Bytes effect[Pure]
  let doc = ebml_get(ebml_get(a, hex"1a45dfa3"), hex"4282")
  if !view_equal(doc, hex"6d6174726f736b61") && !view_equal(doc, hex"7765626d")
    return hex""
  end
  let segment = ebml_get(a, hex"18538067")
  let cluster = ebml_get(segment, hex"1f43b675")
  let block = ebml_get(cluster, hex"a3")
  if len(block) < 5 || block[0] != 129 || block[3] & 6 != 0
    return hex""
  end
  return take(block, 4, len(block) - 4)
end

fn mkv_frame(frame: Bytes, w: Int, h: Int) -> Bytes effect[Pure]
  return container_frame(frame, w, h, false)
end

fn webm_frame(keyframe: Bytes, w: Int, h: Int) -> Bytes effect[Pure]
  return container_frame(keyframe, w, h, true)
end

# RGBA8 copy dispatch. Six little-endian u32 fields for the host.
fn framebuffer(w: Int, h: Int, pitch: Int, capacity: Int) -> Bytes effect[Pure]
  if w < 1 || h < 1 || w > 16384 || h > 16384 || pitch < 4 * w || pitch > 131072 || pitch % 256 != 0
    return hex""
  end
  if capacity < h * pitch
    return hex""
  end
  let size = cat(le(w, 4), le(h, 4))
  let row = cat(le(pitch, 4), le(h * pitch, 4))
  return cat(size, cat(row, cat(le((w + 7) / 8, 4), le((h + 7) / 8, 4))))
end
