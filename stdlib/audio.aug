# SPDX-License-Identifier: Apache-2.0
module audio
import "std.deflate"

fn wav_encode(a: Bytes, rate: Int, ch: Int, width: Int, fp: Bool) -> Bytes effect[Pure]
  if rate < 1 || rate > 384000 || ch < 1 || ch > 8 || width < 1 || width > 4 || fp && width != 4 || len(a) == 0 || len(a) > 16777216
    return hex""
  end
  let stride = ch * width
  if len(a) % stride != 0
    return hex""
  end
  let mut tag = 1
  if fp
    tag = 3
  end
  let mut fmt = cat(cat(le(tag, 2), le(ch, 2)), cat(le(rate, 4), le(rate * stride, 4)))
  fmt = cat(fmt, cat(le(stride, 2), le(8 * width, 2)))
  let tail = cat(cat(hex"64617461", le(len(a), 4)), cat(a, zeros(len(a) % 2)))
  return cat(cat(hex"52494646", le(28 + len(tail), 4)), cat(cat(hex"57415645666d7420", le(16, 4)), cat(fmt, tail)))
end

fn wav_decode(a: Bytes) -> Bytes effect[Pure]
  if len(a) < 44 || len(a) > 16778240 || !view_equal(take(a, 0, 4), hex"52494646") || rd(a, 4, 4) != len(a) - 8 || !view_equal(take(a, 8, 4), hex"57415645")
    return hex""
  end
  let mut step = 0
  let mut pos = 12
  let mut out = hex""
  let mut seen = 0
  while pos + 8 <= len(a)
    let id = take(a, pos, 4)
    let n = rd(a, pos + 4, 4)
    pos = pos + 8
    seen = seen + 1
    if n > len(a) - pos || seen > 64
      return hex""
    end
    if view_equal(id, hex"666d7420")
      if n < 16 || step != 0
        return hex""
      end
      let tag = rd(a, pos, 2)
      let ch = rd(a, pos + 2, 2)
      let rate = rd(a, pos + 4, 4)
      let width = rd(a, pos + 14, 2)
      if ch < 1 || ch > 8 || rate < 1 || rate > 384000 || width % 8 != 0 || width < 8 || width > 32 || tag != 1 && !(tag == 3 && width == 32)
        return hex""
      end
      step = ch * (width / 8)
      if rd(a, pos + 12, 2) != step || rd(a, pos + 8, 4) != step * rate
        return hex""
      end
    end
    if view_equal(id, hex"64617461")
      if step == 0 || n == 0 || n % step != 0 || len(out) > 0
        return hex""
      end
      out = take(a, pos, n)
    end
    pos = pos + n + n % 2
  end
  if pos != len(a)
    return hex""
  end
  return out
end

fn s16(a: Bytes, i: Int) -> Int effect[Pure]
  let n = rd(a, i * 2, 2)
  if n >= 32768
    return n - 65536
  end
  return n
end

fn resample(a: Bytes, src: Int, dst: Int) -> Bytes effect[Pure]
  if src < 1 || src > 384000 || dst < 1 || dst > 384000 || len(a) % 2 != 0 || len(a) > 65536
    return hex""
  end
  let frames = len(a) / 2
  let n = frames * dst / src
  if n > 8192
    return hex""
  end
  let mut i = 0
  let mut r = hex""
  while i < n
    let p = i * src / dst
    let frac = i * src % dst
    let x = s16(a, p)
    let mut y = x
    if p + 1 < frames
      y = s16(a, p + 1)
    end
    r = cat(r, le(65536 + (x * (dst - frac) + y * frac) / dst, 2))
    i = i + 1
  end
  return r
end

fn vad20(a: Bytes, rate: Int, threshold: Int) -> Int effect[Pure]
  if rate < 50 || rate > 384000 || rate % 50 != 0 || len(a) != rate / 25 || threshold < 1 || threshold > 32768
    return -1
  end
  let mut i = 0
  let mut energy = 0
  while i < len(a) / 2
    let x = s16(a, i)
    energy = energy + x * x
    i = i + 1
  end
  if energy >= threshold * threshold * i
    return 1
  end
  return 0
end

fn mp3_bytes(a: Bytes, p: Int) -> Int effect[Pure]
  if p < 0 || p > len(a) - 4 || rb(a, p, 2) != 65531 || a[p + 3] & 3 == 2
    return -1
  end
  let rates = hex"00202830384050607080a0c0e0ff"
  let ix = a[p + 2] / 16
  let f = a[p + 2] / 4 % 4
  if ix == 0 || ix == 15 || f == 3
    return -1
  end
  let mut rate = 44100
  if f == 1
    rate = 48000
  end
  if f == 2
    rate = 32000
  end
  let mut kb = 320
  if ix < 14
    kb = rates[ix]
    if ix == 13
      kb = 256
    end
  end
  let n = 144000 * kb / rate + a[p + 2] / 2 % 2
  if n > len(a) - p
    return -1
  end
  return n
end

# Codebook one, return consumed bits and two signed values biased by one.
fn huff1(a: Bytes, p: Int) -> Bytes effect[Pure]
  if p < 0 || p >= len(a) * 8
    return hex""
  end
  let mut q = p
  let mut x = 0
  let mut y = 0
  if msb(a, q, 1) == 0
    q = q + 1
    if msb(a, q, 1) == 1
      x = 1
    else
      q = q + 1
      y = 1
      if msb(a, q, 1) == 0
        x = 1
      end
    end
  end
  q = q + 1
  if x != 0
    x = 1 - 2 * msb(a, q, 1)
    q = q + 1
  end
  if y != 0
    y = 1 - 2 * msb(a, q, 1)
    q = q + 1
  end
  if p < 0 || q > len(a) * 8
    return hex""
  end
  return cat(oct(q - p), cat(oct(x + 1), oct(y + 1)))
end

fn cosine72(k: Int) -> Float effect[Pure]
  let mut n = k % 144
  if n > 72
    n = n - 144
  end
  let angle = int_to_float(n) * 0.04363323129985824
  let mut term = 1.0
  let mut total = 1.0
  let mut j = 2
  while j <= 26
    term = term * (0.0 - angle * angle) / int_to_float(j * (j - 1))
    total = total + term
    j = j + 2
  end
  return total
end

# Long window, 18 signed Q0 spectral inputs to 36 signed Q0 outputs.
fn imdct36(a: Bytes) -> Bytes effect[Pure]
  if len(a) != 36
    return hex""
  end
  let mut r = hex""
  let mut i = 0
  while i < 36
    let mut sum = 0.0
    let mut j = 0
    while j < 18
      let sample = s16(a, j)
      if sample != 0
        sum = sum + int_to_float(sample) * cosine72((2 * i + 19) * (2 * j + 1))
      end
      j = j + 1
    end
    let v = float_to_int(sum * cosine72(35 - 2 * i))
    if v < -32768 || v > 32767
      return hex""
    end
    r = cat(r, le(v + 65536, 2))
    i = i + 1
  end
  return r
end

fn mp3_zero(a: Bytes) -> Bytes effect[Pure]
  let mut p = 0
  let mut out = hex""
  let mut reservoir = 0
  while p < len(a)
    let n = mp3_bytes(a, p)
    if n < 21 || a[p + 3] / 64 != 3 || msb(a, 8 * (p + 4), 9) > reservoir || len(out) >= 2304 * 32
      return hex""
    end
    let mut g = 0
    while g < 2
      let q = (p + 4) * 8 + 18 + 59 * g
      if msb(a, q, 12) != 0 || msb(a, q + 12, 9) != 0 || msb(a, q + 29, 4) != 0 || msb(a, q + 33, 1) != 0
        return hex""
      end
      let block = imdct36(zeros(36))
      if !view_equal(block, zeros(72))
        return hex""
      end
      out = cat(out, zeros(1152))
      g = g + 1
    end
    reservoir = reservoir + n - 21
    p = p + n
  end
  return out
end

# MPEG-1 unprotected frames. Emit offset, size, mode, reservoir offset.
fn mp3_index(a: Bytes) -> Bytes effect[Pure]
  let mut p = 0
  let mut r = hex""
  while p < len(a)
    let n = mp3_bytes(a, p)
    if n < 36 || len(r) >= 8192
      return hex""
    end
    r = cat(r, cat(le(p, 4), cat(le(n, 2), cat(oct(a[p + 3] / 64), le(msb(a, 8 * (p + 4), 9), 2)))))
    p = p + n
  end
  return r
end

# Decode the first long-window granule, subband zero, into signed Q12.
# Limit to one Huffman pair, no count1 region, scale factor size zero.
fn mp3_hybrid(a: Bytes) -> Bytes effect[Pure]
  if mp3_bytes(a, 0) < 21 || a[3] / 64 != 3 || msb(a, 32, 9) != 0
    return hex""
  end
  let q = 50
  let width = msb(a, q, 12)
  let gain = msb(a, q + 21, 8)
  if msb(a, q + 12, 9) != 1 || gain != 210 || msb(a, q + 29, 5) != 0 || msb(a, q + 34, 5) != 1
    return hex""
  end
  let pair = huff1(a, 168)
  if len(pair) != 3 || pair[0] != width
    return hex""
  end
  let x = le(65536 + 4096 * (pair[1] - 1), 2)
  let y = le(65536 + 4096 * (pair[2] - 1), 2)
  return imdct36(cat(cat(x, y), zeros(32)))
end
