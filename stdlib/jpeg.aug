# SPDX-License-Identifier: Apache-2.0
module jpeg
import "std.deflate"

fn jpeg_symbol(a: Bytes, p: Int, t: Bytes) -> Int effect[Pure]
  if len(t) < 17
    return -1
  end
  let mut start = 0
  let mut index = 16
  let mut n = 1
  while n <= 16
    let code = msb(a, p, n)
    let count = t[n - 1]
    if code < 0 || index + count > len(t) || start + count >= powtwo(n)
      return -1
    end
    if code >= start && code < start + count
      return (p + n) * 256 + t[index + code - start]
    end
    start = 2 * (start + count)
    index = index + count
    n = n + 1
  end
  return -1
end

fn jpeg_gray8(a: Bytes) -> Bytes effect[Pure]
  if len(a) > 65536 || rb(a, 0, 2) != 65496 || rb(a, len(a) - 2, 2) != 65497
    return hex""
  end
  let mut p = 2
  let mut quant = 0
  let mut frame = false
  let mut dc = hex""
  let mut ac = hex""
  while p + 4 < len(a)
    let id = rb(a, p, 2)
    let n = rb(a, p + 2, 2)
    if n < 2 || p + 2 + n > len(a) - 2
      return hex""
    end
    let v = take(a, p + 4, n - 2)
    p = p + 2 + n
    if id == 65499
      if n != 67 || v[0] != 0 || quant != 0
        return hex""
      end
      let mut j = 1
      while j < 65
        if v[j] == 0
          return hex""
        end
        j = j + 1
      end
      quant = v[1]
    else if id == 65472
      if frame || !view_equal(v, hex"080008000801011100")
        return hex""
      end
      frame = true
    else if id == 65476
      if n < 20 || v[0] != 0 && v[0] != 16
        return hex""
      end
      let mut j = 1
      let mut cnt = 0
      let mut space = 1
      while j < 17
        cnt = cnt + v[j]
        space = space * 2 - v[j]
        if space < 1
          return hex""
        end
        j = j + 1
      end
      if cnt + 17 != len(v)
        return hex""
      end
      if v[0] == 0
        dc = take(v, 1, 16 + cnt)
      else
        ac = take(v, 1, 16 + cnt)
      end
    else
      if id == 65498
        if !frame || quant == 0 || !view_equal(v, hex"010100003f00")
          return hex""
        end
        let mut data = hex""
        while p < len(a) - 2
          if len(data) >= 6
            return hex""
          end
          data = cat(data, oct(a[p]))
          if a[p] == 255
            p = p + 1
            if a[p] != 0
              return hex""
            end
          end
          p = p + 1
        end
        let sym = jpeg_symbol(data, 0, dc)
        if sym < 0 || sym % 256 > 11
          return hex""
        end
        let size = sym % 256
        let mut value = msb(data, sym / 256, size)
        if value < 0
          return hex""
        end
        if size > 0 && value < powtwo(size - 1)
          value = value + 1 - powtwo(size)
        end
        let last = jpeg_symbol(data, sym / 256 + size, ac)
        if last < 0 || last % 256 != 0 || len(data) * 8 - last / 256 > 7
          return hex""
        end
        let pad = len(data) * 8 - last / 256
        if msb(data, last / 256, pad) != powtwo(pad) - 1
          return hex""
        end
        # A constant block has only its dequantized DC coefficient.
        let sample = value * quant + 1028
        if sample <= 0
          return zeros(64)
        end
        if sample >= 2040
          return rep(255, 64)
        end
        return rep(sample / 8, 64)
      end
      if id < 65504 || id > 65519
        return hex""
      end
    end
  end
  return hex""
end
