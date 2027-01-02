# SPDX-License-Identifier: Apache-2.0
module deflate
import "std.binary"

fn zeros(n: Int) -> Bytes effect[Pure]
  let mut r = hex""
  let mut k = n
  let mut s = hex"00"
  while k > 0
    if k % 2 == 1
      r = cat(r, s)
    end
    s = cat(s, s)
    k = k / 2
  end
  return r
end

fn rep(v: Int, n: Int) -> Bytes effect[Pure]
  let mut r = hex""
  let mut s = oct(v)
  let mut k = n
  while k > 0
    if k % 2 == 1
      r = cat(r, s)
    end
    s = cat(s, s)
    k = k / 2
  end
  return r
end

fn powtwo(n: Int) -> Int effect[Pure]
  let mut p = 1
  let mut j = 0
  while j < n
    p = p * 2
    j = j + 1
  end
  return p
end

fn bits(a: Bytes, p: Int, n: Int) -> Int effect[Pure]
  if p < 0 || n < 0 || n > 30 || p > len(a) * 8 - n
    return -1
  end
  let mut x = 0
  let mut j = n
  while j > 0
    j = j - 1
    x = x * 2 + a[(p + j) / 8] / powtwo((p + j) % 8) % 2
  end
  return x
end

fn adler(a: Bytes) -> Int effect[Pure]
  let mut x = 1
  let mut y = 0
  let mut i = 0
  while i < len(a)
    x = (x + a[i]) % 65521
    y = (y + x) % 65521
    i = i + 1
  end
  return x + 65536 * y
end

fn deflate_store(a: Bytes) -> Bytes effect[Pure]
  if len(a) > 65535
    return hex""
  end
  return cat(cat(hex"01", le(len(a), 2)), cat(le(65535 - len(a), 2), a))
end

fn zip_stream(a: Bytes, gz: Bool) -> Bytes effect[Pure]
  if len(a) > 65535
    return hex""
  end
  if gz
    return cat(cat(hex"1f8b08000000000000ff", compress(a)), cat(le(crc(a), 4), le(len(a), 4)))
  end
  return cat(cat(hex"7801", compress(a)), be(adler(a), 4))
end

# Canonical prefix codes by length, then symbol.
fn table(width: Bytes, limit: Int) -> Bytes effect[Pure]
  let mut r = hex""
  let mut code = 0
  let mut n = 1
  let mut used = 0
  while n <= limit
    let mut i = 0
    let mut group = hex""
    while i < len(width)
      if width[i] == n
        group = cat(group, le(i, 2))
        used = used + 1
      end
      i = i + 1
    end
    let cnt = len(group) / 2
    if code + cnt > powtwo(n)
      return hex""
    end
    r = cat(r, cat(le(cnt, 2), group))
    code = (code + cnt) * 2
    n = n + 1
  end
  if code != powtwo(limit + 1) && !(limit == 15 && (used == 0 || used == 1 && rd(r, 0, 2) == 1))
    return hex""
  end
  return r
end

fn symbol(a: Bytes, pos: Int, t: Bytes) -> Int effect[Pure]
  let mut p = pos
  let mut i = 0
  let mut code = 0
  while i < len(t) && p < len(a) * 8
    code = code * 2 + bits(a, p, 1)
    p = p + 1
    let count = rd(t, i, 2)
    if code < count
      return p * 1024 + rd(t, i + 2 + code * 2, 2)
    end
    code = code - count
    i = i + 2 + count * 2
  end
  return -1
end

fn inflate(a: Bytes) -> Bytes effect[Pure]
  if len(a) > 65536
    return hex""
  end
  let mut out = hex""
  let mut p = 0
  let mut finalbit = 0
  let mut blocks = 0
  while finalbit == 0
    blocks = blocks + 1
    finalbit = bits(a, p, 1)
    let kind = bits(a, p + 1, 2)
    p = p + 3
    if kind < 0 || kind == 3 || blocks > 16
      return hex""
    end
    if kind == 0
      let off = (p + 7) / 8
      let n = rd(a, off, 2)
      if n < 0 || rd(a, off + 2, 2) != 65535 - n || off + 4 + n > len(a) || n + len(out) > 65535
        return hex""
      end
      out = cat(out, take(a, off + 4, n))
      p = 8 * (off + 4 + n)
    else
      let mut lit = hex""
      let mut dst = hex""
      if kind == 1
        lit = table(cat(cat(rep(8, 144), rep(9, 112)), cat(rep(7, 24), rep(8, 8))), 15)
        dst = table(rep(5, 32), 15)
      else
        let nl = 257 + bits(a, p, 5)
        let nd = 1 + bits(a, p + 5, 5)
        let nc = 4 + bits(a, p + 10, 4)
        p = p + 14
        if nl > 286 || nd < 1 || p + 3 * nc > len(a) * 8
          return hex""
        end
        let order = hex"03110f0d0b0907050406080a0c0e1012000102"
        let mut cl = hex""
        let mut j = 0
        while j < 19
          let mut size = 0
          if order[j] < nc
            size = bits(a, p + 3 * order[j], 3)
          end
          cl = cat(cl, oct(size))
          j = j + 1
        end
        p = p + 3 * nc
        let ct = table(cl, 7)
        let mut widths = hex""
        while len(widths) < nl + nd
          let pair = symbol(a, p, ct)
          if pair < 0
            return hex""
          end
          p = pair / 1024
          let token = pair % 1024
          let mut count = 1
          let mut val = token
          if token >= 16
            val = 0
            let mut extra = 3
            let mut base = 3
            if token == 16
              if len(widths) == 0
                return hex""
              end
              val = widths[len(widths) - 1]
              extra = 2
            end
            if token == 18
              extra = 7
              base = 11
            end
            count = base + bits(a, p, extra)
            p = p + extra
            if p > len(a) * 8
              return hex""
            end
          end
          widths = cat(widths, rep(val, count))
        end
        if len(widths) != nl + nd || widths[256] == 0
          return hex""
        end
        lit = table(take(widths, 0, nl), 15)
        dst = table(take(widths, nl, nd), 15)
      end
      if len(lit) == 0 || len(dst) == 0
        return hex""
      end
      let mut done = false
      while !done
        let q = symbol(a, p, lit)
        if q < 0
          return hex""
        end
        p = q / 1024
        let sym = q % 1024
        if sym < 256
          out = cat(out, oct(sym))
        else if sym == 256
          done = true
        else
          if sym > 285
            return hex""
          end
          let mut size = sym - 254
          if sym >= 265 && sym < 285
            let e = (sym - 261) / 4
            size = 3 + (4 + (sym - 265) % 4) * powtwo(e) + bits(a, p, e)
            p = p + e
          end
          if sym == 285
            size = 258
          end
          let d = symbol(a, p, dst)
          if d < 0 || d % 1024 > 29
            return hex""
          end
          p = d / 1024
          let ds = d % 1024
          let mut dist = ds + 1
          if ds > 3
            let e2 = ds / 2 - 1
            dist = 1 + (2 + ds % 2) * powtwo(e2) + bits(a, p, e2)
            p = p + e2
          end
          if p > len(a) * 8 || dist > len(out) || dist < 1 || len(out) + size > 8192
            return hex""
          end
          let mut k = 0
          while k < size
            out = cat(out, oct(out[len(out) - dist]))
            k = k + 1
          end
        end
        if len(out) > 8192
          return hex""
        end
      end
    end
  end
  if (p + 7) / 8 != len(a)
    return hex""
  end
  return out
end

fn unzip_stream(a: Bytes, gz: Bool) -> Bytes effect[Pure]
  if gz
    let start = gz_start(a)
    if start < 0
      return hex""
    end
    let raw = inflate(take(a, start, len(a) - start - 8))
    if rd(a, len(a) - 8, 4) != crc(raw) || rd(a, len(a) - 4, 4) != len(raw)
      return hex""
    end
    return raw
  end
  if len(a) < 8 || a[0] % 16 != 8 || a[0] > 120 || rb(a, 0, 2) % 31 != 0 || a[1] & 32 != 0
    return hex""
  end
  let raw2 = inflate(take(a, 2, len(a) - 6))
  if rb(a, len(a) - 4, 4) != adler(raw2)
    return hex""
  end
  return raw2
end

# Pack canonical Huffman codes in LSB-first byte order.
fn rev(x: Int, width: Int) -> Int effect[Pure]
  let mut n = width
  let mut r = 0
  let mut v = x
  while n > 0
    r = r * 2 + v % 2
    v = v / 2
    n = n - 1
  end
  return r
end

fn compress(a: Bytes) -> Bytes effect[Pure]
  if len(a) > 8192
    return deflate_store(a)
  end
  let mut out = hex""
  let mut data = 3
  let mut used = 3
  let mut i = 0
  while i < len(a)
    let mut run = 0
    if i > 0
      while run < 10 && i + run < len(a) && a[i + run] == a[i - 1]
        run = run + 1
      end
    end
    let mut width = 8
    let mut code = 48 + a[i]
    if run >= 3
      # Fixed length codes 257..264 followed by distance symbol zero.
      data = data + rev(run - 2, 7) * powtwo(used)
      used = used + 12
      i = i + run
    else
      if a[i] > 143
        width = 9
        code = 256 + a[i]
      end
      data = data + rev(code, width) * powtwo(used)
      used = used + width
      i = i + 1
    end
    while used >= 8
      out = cat(out, oct(data))
      data = data / 256
      used = used - 8
    end
  end
  out = cat(out, le(data, (used + 14) / 8))
  if len(out) >= len(a) + 5
    return deflate_store(a)
  end
  return out
end

fn gz_start(a: Bytes) -> Int effect[Pure]
  if len(a) < 20 || len(a) > 65536 || rb(a, 0, 3) != 2067208 || a[3] > 31
    return -1
  end
  let mut i = 10
  if a[3] & 4 != 0
    i = i + 2 + rd(a, 10, 2)
  end
  let mut f = 8
  while f <= 16
    if a[3] & f != 0
      while i < len(a) && a[i] != 0
        i = i + 1
      end
      i = i + 1
    end
    f = 2 * f
  end
  if i > len(a) - 10
    return -1
  end
  if a[3] & 2 != 0
    if rd(a, i, 2) != crc(take(a, 0, i)) % 65536
      return -1
    end
    i = i + 2
  end
  return i
end

fn msb(a: Bytes, p: Int, n: Int) -> Int effect[Pure]
  if p < 0 || n < 0 || n > 30 || p > 8 * len(a) - n
    return -1
  end
  let mut i = 0
  let mut r = 0
  while i < n
    r = 2 * r + bits(a, 8 * ((p + i) / 8) + 7 - (p + i) % 8, 1)
    i = i + 1
  end
  return r
end
