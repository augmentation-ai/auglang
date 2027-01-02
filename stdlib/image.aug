# SPDX-License-Identifier: Apache-2.0
module image
import "std.deflate"
import "std.media.jpeg"

fn dims(w: Int, h: Int, c: Int) -> Bool effect[Pure]
  return w > 0 && h > 0 && w <= 1024 && h <= 1024 && (c == 3 || c == 4) && w * h * c <= 6144
end

fn mag(x: Int) -> Int effect[Pure]
  if x < 0
    return -x
  end
  return x
end

fn predict(mode: Int, l: Int, u: Int, d: Int) -> Int effect[Pure]
  if mode == 0
    return 0
  end
  if mode == 1
    return l
  end
  if mode == 2
    return u
  end
  if mode == 3
    return (l + u) / 2
  end
  let x = mag(u - d)
  let y = mag(l - d)
  let z = mag(l + u - 2 * d)
  if x <= y && x <= z
    return l
  end
  if y <= z
    return u
  end
  return d
end

fn scan(a: Bytes, w: Int, h: Int, c: Int, encode: Bool) -> Bytes effect[Pure]
  if !dims(w, h, c)
    return hex""
  end
  let stride = w * c
  let mut r = hex""
  let mut y = 0
  let mut i = 0
  while y < h
    if i >= len(a)
      return hex""
    end
    let mut mode = y % 5
    if encode
      r = cat(r, oct(mode))
    else
      mode = a[i]
      i = i + 1
    end
    if mode > 4 || i + stride > len(a)
      return hex""
    end
    let mut x = 0
    while x < stride
      let mut src = r
      let mut j = len(r)
      if encode
        src = a
        j = i
      end
      let mut l = 0
      let mut u = 0
      let mut d = 0
      if x >= c
        l = src[j - c]
      end
      if y > 0
        u = src[j - stride]
        if x >= c
          d = src[j - stride - c]
        end
      end
      let mut delta = predict(mode, l, u, d)
      if encode
        delta = 256 - delta
      end
      r = cat(r, oct(a[i] + delta))
      i = i + 1
      x = x + 1
    end
    y = y + 1
  end
  if i != len(a)
    return hex""
  end
  return r
end

fn pngpart(t: Bytes, b: Bytes) -> Bytes effect[Pure]
  let s = cat(t, b)
  return cat(be(len(b), 4), cat(s, be(crc(s), 4)))
end

fn png_encode(a: Bytes, w: Int, h: Int, c: Int) -> Bytes effect[Pure]
  let raw = scan(a, w, h, c, true)
  if len(raw) == 0
    return hex""
  end
  let hdr = cat(cat(be(w, 4), be(h, 4)), cat(hex"08", cat(oct(2 + 4 * (c - 3)), zeros(3))))
  return cat(cat(hex"89504e470d0a1a0a", pngpart(hex"49484452", hdr)), cat(pngpart(hex"49444154", zip_stream(raw, false)), pngpart(hex"49454e44", hex"")))
end

fn png_decode(a: Bytes) -> Bytes effect[Pure]
  if len(a) > 65536 || !view_equal(take(a, 0, 8), hex"89504e470d0a1a0a")
    return hex""
  end
  let mut p = 8
  let mut w = 0
  let mut h = 0
  let mut c = 0
  let mut data = hex""
  let mut chunks = 0
  while p + 12 <= len(a) && chunks < 128
    let n = rb(a, p, 4)
    if n > len(a) - p - 12 || rb(a, p + n + 8, 4) != crc(take(a, p + 4, n + 4))
      return hex""
    end
    let t = take(a, p + 4, 4)
    let v = take(a, p + 8, n)
    p = p + n + 12
    chunks = chunks + 1
    if chunks == 1
      if !view_equal(t, hex"49484452") || n != 13 || v[8] != 8 || v[9] != 2 && v[9] != 6 || rb(v, 10, 3) != 0
        return hex""
      end
      w = rb(v, 0, 4)
      h = rb(v, 4, 4)
      c = 3 + (v[9] - 2) / 4
      if !dims(w, h, c)
        return hex""
      end
    else if view_equal(t, hex"49444154")
      data = cat(data, v)
    else
      if view_equal(t, hex"49454e44")
        if n != 0 || p != len(a)
          return hex""
        end
        return scan(unzip_stream(data, false), w, h, c, false)
      end
      if t[0] & 32 == 0 && !view_equal(t, hex"504c5445")
        return hex""
      end
    end
  end
  return hex""
end

fn qoi_encode(a: Bytes, w: Int, h: Int, c: Int) -> Bytes effect[Pure]
  if !dims(w, h, c) || len(a) != w * h * c
    return hex""
  end
  let mut r = cat(hex"716f6966", cat(be(w, 4), cat(be(h, 4), be(c * 256, 2))))
  let mut i = 0
  while i < len(a)
    r = cat(r, cat(oct(251 + c), take(a, i, c)))
    i = i + c
  end
  return cat(r, hex"0000000000000001")
end

fn qoi_decode(a: Bytes) -> Bytes effect[Pure]
  let w = rb(a, 4, 4)
  let h = rb(a, 8, 4)
  if len(a) < 23 || !view_equal(take(a, 0, 4), hex"716f6966") || !dims(w, h, a[12]) || a[13] > 1 || !view_equal(take(a, len(a) - 8, 8), hex"0000000000000001")
    return hex""
  end
  let mut tab = zeros(256)
  let mut px = hex"000000ff"
  let mut out = hex""
  let mut p = 14
  while len(out) < w * h * a[12]
    if p >= len(a) - 8
      return hex""
    end
    let b0 = a[p]
    p = p + 1
    let mut run = 1
    if b0 >= 254
      let n = b0 - 251
      if p + n > len(a) - 8
        return hex""
      end
      let mut col = take(a, p, n)
      if n == 3
        col = cat(col, oct(px[3]))
      end
      px = col
      p = p + n
    else if b0 < 64
      px = take(tab, b0 * 4, 4)
    else if b0 >= 192
      run = b0 - 191
    else
      let mut dr = b0 / 16 % 4 - 2
      let mut dg = b0 / 4 % 4 - 2
      let mut db = b0 % 4 - 2
      if b0 >= 128
        if p >= len(a) - 8
          return hex""
        end
        dg = b0 % 64 - 32
        dr = dg + a[p] / 16 - 8
        db = dg + a[p] % 16 - 8
        p = p + 1
      end
      px = cat(cat(oct(px[0] + dr + 256), oct(px[1] + dg + 256)), cat(oct(px[2] + db + 256), oct(px[3])))
    end
    let idx = (px[0] * 3 + px[1] * 5 + px[2] * 7 + px[3] * 11) % 64 * 4
    tab = cat(take(tab, 0, idx), cat(px, take(tab, idx + 4, 252 - idx)))
    while run > 0
      out = cat(out, take(px, 0, a[12]))
      run = run - 1
    end
  end
  if p != len(a) - 8 || len(out) != w * h * a[12]
    return hex""
  end
  return out
end

fn flip_bgr(data: Bytes, w: Int, h: Int, encode: Bool) -> Bytes effect[Pure]
  if !dims(w, h, 3)
    return hex""
  end
  let pad = (4 - 3 * w % 4) % 4
  let mut stride = w * 3
  if !encode
    stride = stride + pad
  end
  if len(data) != stride * h
    return hex""
  end
  let mut r = hex""
  let mut y = h
  while y > 0
    y = y - 1
    let mut i = y * stride
    while i < y * stride + w * 3
      r = cat(r, le(rb(data, i, 3), 3))
      i = i + 3
    end
    if encode
      r = cat(r, zeros(pad))
    end
  end
  return r
end

fn bmp_encode(a: Bytes, w: Int, h: Int) -> Bytes effect[Pure]
  let b = flip_bgr(a, w, h, true)
  if len(b) == 0
    return hex""
  end
  let head = cat(hex"424d", cat(le(54 + len(b), 4), hex"000000003600000028000000"))
  return cat(head, cat(cat(le(w, 4), le(h, 4)), cat(hex"0100180000000000", cat(le(len(b), 4), cat(zeros(16), b)))))
end

fn bmp_decode(a: Bytes) -> Bytes effect[Pure]
  if len(a) < 54 || rd(a, 0, 2) != 19778 || rd(a, 2, 4) != len(a) || rd(a, 10, 4) != 54 || rd(a, 14, 4) != 40 || rd(a, 26, 4) != 1572865 || rd(a, 30, 4) != 0
    return hex""
  end
  return flip_bgr(take(a, 54, len(a) - 54), rd(a, 18, 4), rd(a, 22, 4), false)
end

fn ppm_encode(a: Bytes, w: Int, h: Int) -> Bytes effect[Pure]
  if !dims(w, h, 3) || len(a) != w * h * 3
    return hex""
  end
  return cat(utf8_bytes(str_concat("P6\n", str_concat(format_int(w), str_concat(" ", str_concat(format_int(h), "\n255\n"))))), a)
end

fn ppm_decode(a: Bytes) -> Bytes effect[Pure]
  if !view_equal(take(a, 0, 3), hex"50360a")
    return hex""
  end
  let mut i = 3
  let mut w = 0
  let mut h = 0
  while i < len(a) && a[i] >= 48 && a[i] <= 57 && w <= 1024
    w = w * 10 + a[i] - 48
    i = i + 1
  end
  if i >= len(a) || a[i] != 32
    return hex""
  end
  i = i + 1
  while i < len(a) && a[i] >= 48 && a[i] <= 57 && h <= 1024
    h = h * 10 + a[i] - 48
    i = i + 1
  end
  if !dims(w, h, 3) || !view_equal(take(a, i, 5), hex"0a3235350a") || len(a) != i + 5 + w * h * 3
    return hex""
  end
  return take(a, i + 5, w * h * 3)
end
