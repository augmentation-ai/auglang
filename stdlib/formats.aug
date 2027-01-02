# SPDX-License-Identifier: Apache-2.0
module formats
import "std.deflate"

fn octal(x: Int, n: Int) -> Bytes effect[Pure]
  let mut val = x
  let mut r = hex"00"
  while len(r) < n
    r = cat(oct(48 + val % 8), r)
    val = val / 8
  end
  return r
end

fn unoct(a: Bytes, start: Int, n: Int) -> Int effect[Pure]
  if start < 0 || n < 1 || n > 12 || start > len(a) - n
    return -1
  end
  let mut value = 0
  let mut k = 0
  let mut done = false
  while k < n
    let b = a[start + k]
    if b == 0 || b == 32
      done = true
    else
      if done || b < 48 || b > 55
        return -1
      end
      value = value * 8 + b - 48
    end
    k = k + 1
  end
  return value
end

fn tar_sum(a: Bytes) -> Int effect[Pure]
  if len(a) < 512
    return -1
  end
  let mut sum = 0
  let mut i = 0
  while i < 512
    if i >= 148 && i < 156
      sum = sum + 32
    else
      sum = sum + a[i]
    end
    i = i + 1
  end
  return sum
end

fn tar_name(name: Bytes) -> Bool effect[Pure]
  if len(name) < 1 || len(name) > 100 || name[0] == 46
    return false
  end
  let mut i = 0
  while i < len(name)
    let v = name[i]
    if v < 32 || v > 126 || v == 47 || v == 92 || v == 58
      return false
    end
    i = i + 1
  end
  return true
end

fn tar_write(name: Bytes, data: Bytes) -> Bytes effect[Pure]
  if !tar_name(name) || len(data) > 16777216
    return hex""
  end
  let mut h = cat(name, zeros(100 - len(name)))
  h = cat(h, cat(octal(420, 8), cat(octal(0, 8), octal(0, 8))))
  h = cat(h, cat(octal(len(data), 12), octal(0, 12)))
  let suffix = cat(cat(hex"30", zeros(100)), cat(hex"7573746172003030", zeros(247)))
  let check = cat(octal(tar_sum(cat(h, cat(zeros(8), suffix))), 7), oct(32))
  return cat(cat(h, cat(check, suffix)), cat(data, zeros(1024 + (512 - len(data) % 512) % 512)))
end

fn tar_read(a: Bytes) -> Bytes effect[Pure]
  if len(a) < 1536 || len(a) > 16800000 || len(a) % 512 != 0 || !view_equal(take(a, 257, 8), hex"7573746172003030") || a[156] != 48 || a[345] != 0 || unoct(a, 148, 8) != tar_sum(a)
    return hex""
  end
  let mut i = 0
  while i < 100 && a[i] != 0
    i = i + 1
  end
  if !tar_name(take(a, 0, i))
    return hex""
  end
  let size = unoct(a, 124, 12)
  if size < 0 || size > len(a) - 1536
    return hex""
  end
  i = 512 + size
  while i < len(a)
    if a[i] != 0
      return hex""
    end
    i = i + 1
  end
  return take(a, 512, size)
end

# LE length-prefixed fields. FFFF terminates each record.
fn csv_parse(a: Bytes, sep: Int) -> Bytes effect[Pure]
  if len(a) > 8192 || !valid_text(a) || sep != 44 && sep != 9
    return hex""
  end
  let mut r = hex""
  let mut i = 0
  let mut cols = 0
  let mut width = 0
  let mut more = true
  while more
    let mut quoted = i < len(a) && a[i] == 34
    if quoted
      i = i + 1
    end
    let mut field = hex""
    let mut stop = false
    while i < len(a) && !stop
      let ch = a[i]
      if ch == 0
        return hex""
      end
      if quoted
        if ch == 34
          if i + 1 < len(a) && a[i + 1] == 34
            field = cat(field, oct(34))
            i = i + 2
          else
            i = i + 1
            quoted = false
            stop = true
          end
        else
          field = cat(field, oct(ch))
          i = i + 1
        end
      else
        if ch == 34
          return hex""
        end
        if ch == sep || ch == 13 || ch == 10
          stop = true
        else
          field = cat(field, oct(ch))
          i = i + 1
        end
      end
    end
    if quoted
      return hex""
    end
    r = cat(r, cat(le(len(field), 2), field))
    cols = cols + 1
    if i < len(a) && a[i] == sep
      i = i + 1
    else
      if i < len(a) && a[i] == 13
        i = i + 1
        if i == len(a)
          return hex""
        end
      end
      if i < len(a)
        if a[i] != 10
          return hex""
        end
        i = i + 1
      end
      if width == 0
        width = cols
      end
      if cols != width
        return hex""
      end
      cols = 0
      r = cat(r, hex"ffff")
      more = i < len(a)
    end
  end
  return r
end

fn csv_emit(records: Bytes, sep: Int) -> Bytes effect[Pure]
  if len(records) > 32768 || sep != 9 && sep != 44
    return hex""
  end
  let mut r = hex""
  let mut i = 0
  let mut start = true
  while i < len(records)
    let n = rd(records, i, 2)
    i = i + 2
    if n < 0
      return hex""
    end
    if n == 65535
      if start
        return hex""
      end
      r = cat(r, hex"0d0a")
      start = true
    else
      if i + n > len(records)
        return hex""
      end
      if !start
        r = cat(r, oct(sep))
      end
      r = cat(r, oct(34))
      let endpos = i + n
      while i < endpos
        if records[i] == 34
          r = cat(r, oct(34))
        end
        r = cat(r, oct(records[i]))
        i = i + 1
      end
      r = cat(r, oct(34))
      start = false
    end
  end
  if !start
    return hex""
  end
  return r
end

fn blank(ch: Int) -> Bool effect[Pure]
  return ch == 32 || ch == 9
end

fn bare(k: Bytes) -> Bool effect[Pure]
  if len(k) == 0
    return false
  end
  let mut i = 0
  while i < len(k)
    let x = k[i]
    if !(x >= 48 && x <= 57) && !(x >= 65 && x <= 90) && !(x >= 97 && x <= 122) && x != 95 && x != 45
      return false
    end
    i = i + 1
  end
  return true
end

fn trim_b(a: Bytes) -> Bytes effect[Pure]
  let mut i = 0
  let mut j = len(a)
  while i < j && blank(a[i])
    i = i + 1
  end
  while j > i && blank(a[j - 1])
    j = j - 1
  end
  return take(a, i, j - i)
end

fn scalar_kind(v: Bytes) -> Int effect[Pure]
  if len(v) == 0
    return 0
  end
  if view_equal(v, hex"74727565") || view_equal(v, hex"66616c7365")
    return 1
  end
  let mut i = 0
  if v[0] == 34 || v[0] == 39
    if len(v) < 2 || v[len(v) - 1] != v[0]
      return 0
    end
    i = 1
    while i < len(v) - 1
      if v[i] == v[0] || v[i] < 32 && v[i] != 9 || v[i] == 127
        return 0
      end
      if v[i] == 92 && v[0] == 34
        i = i + 1
        if i >= len(v) - 1 || !(v[i] == 34 || v[i] == 92 || v[i] == 110 || v[i] == 114 || v[i] == 116 || v[i] == 98 || v[i] == 102)
          return 0
        end
      end
      i = i + 1
    end
    return 2
  end
  if calendar(v)
    return 6
  end
  return num_kind(v)
end

fn toml_parse(a: Bytes) -> Bytes effect[Pure]
  if len(a) > 8192 || !valid_text(a)
    return hex""
  end
  let mut i = 0
  let mut result = hex""
  let mut section = hex""
  let mut keys = hex"7c"
  while i < len(a)
    let start = i
    let mut quote = 0
    let mut comment = false
    let mut finish = -1
    while i < len(a) && a[i] != 10 && a[i] != 13
      let b = a[i]
      if b == 127 || b < 32 && b != 9
        return hex""
      end
      if !comment
        if quote == 0
          if b == 35
            comment = true
            finish = i
          end
          if b == 34 || b == 39
            quote = b
          end
        else if b == quote
          quote = 0
        else if b == 92 && quote == 34
          i = i + 1
        end
      end
      i = i + 1
    end
    if quote != 0 || i > len(a)
      return hex""
    end
    if finish < 0
      finish = i
    end
    let line = trim_b(take(a, start, finish - start))
    if i < len(a) && a[i] == 13
      i = i + 1
      if i >= len(a) || a[i] != 10
        return hex""
      end
    end
    i = i + 1
    if len(line) > 0
      let mut k = hex""
      let mut value = hex""
      let mut kind = 0
      if line[0] == 91
        if line[len(line) - 1] != 93
          return hex""
        end
        k = trim_b(take(line, 1, len(line) - 2))
        section = hex""
      else
        let mut j = 0
        while j < len(line) && line[j] != 61
          j = j + 1
        end
        if j >= len(line)
          return hex""
        end
        k = trim_b(take(line, 0, j))
        value = trim_b(take(line, j + 1, len(line) - j - 1))
        kind = value_kind(value, 0)
        if kind == 0
          return hex""
        end
      end
      if !bare(k) || len(k) > 255
        return hex""
      end
      let key = cat(section, cat(k, hex"7c"))
      if str_contains(str_from_bytes(keys), str_from_bytes(cat(hex"7c", key)))
        return hex""
      end
      keys = cat(keys, key)
      if kind == 0
        section = cat(k, hex"2e")
      end
      result = cat(result, cat(cat(oct(kind), oct(len(k))), cat(le(len(value), 2), cat(k, value))))
    end
  end
  return result
end

fn toml_emit(records: Bytes) -> Bytes effect[Pure]
  if len(records) > 24576
    return hex""
  end
  let mut r = hex""
  let mut p = 0
  while p < len(records)
    if p + 4 > len(records)
      return hex""
    end
    let kind = records[p]
    let n = records[p + 1]
    let m = rd(records, p + 2, 2)
    p = p + 4
    if p + n + m > len(records)
      return hex""
    end
    let k = take(records, p, n)
    let val = take(records, p + n, m)
    p = p + n + m
    if kind == 0
      r = cat(r, cat(hex"5b", cat(k, hex"5d0a")))
    else
      r = cat(r, cat(k, cat(hex"203d20", cat(val, hex"0a"))))
    end
  end
  if !view_equal(toml_parse(r), records)
    return hex""
  end
  return r
end

fn valid_text(a: Bytes) -> Bool effect[Pure]
  let mut p = 0
  while p < len(a)
    let first = a[p]
    p = p + 1
    if first == 0 || first >= 128 && first < 194 || first > 244
      return false
    end
    if first >= 194
      let mut n = 1
      if first >= 224
        n = 2
      end
      if first >= 240
        n = 3
      end
      if p + n > len(a) || first == 224 && a[p] < 160 || first == 237 && a[p] > 159 || first == 240 && a[p] < 144 || first == 244 && a[p] > 143
        return false
      end
      while n > 0
        if a[p] < 128 || a[p] > 191
          return false
        end
        n = n - 1
        p = p + 1
      end
    end
  end
  return true
end

fn value_kind(v: Bytes, depth: Int) -> Int effect[Pure]
  if depth > 12 || len(v) == 0
    return 0
  end
  if v[0] != 91
    return scalar_kind(v)
  end
  if len(v) < 2 || v[len(v) - 1] != 93
    return 0
  end
  let mut start = 1
  let mut pos = 1
  let mut quote = 0
  let mut nested = 0
  while pos < len(v) - 1
    let b = v[pos]
    if quote != 0
      if b == quote
        quote = 0
      else if b == 92 && quote == 34
        pos = pos + 1
      end
    else
      if b == 34 || b == 39
        quote = b
      end
      if b == 91
        nested = nested + 1
      end
      if b == 93
        nested = nested - 1
      end
      if nested < 0 || nested > 12
        return 0
      end
      if b == 44 && nested == 0
        if value_kind(trim_b(take(v, start, pos - start)), depth + 1) == 0
          return 0
        end
        start = pos + 1
      end
    end
    pos = pos + 1
  end
  if quote != 0 || nested != 0
    return 0
  end
  let last = trim_b(take(v, start, len(v) - 1 - start))
  if len(last) > 0 && value_kind(last, depth + 1) == 0
    return 0
  end
  return 5
end

fn digit_value(b: Int) -> Int effect[Pure]
  if b >= 48 && b <= 57
    return b - 48
  end
  if b >= 65 && b <= 70
    return b - 55
  end
  if b >= 97 && b <= 102
    return b - 87
  end
  return 16
end

fn dec_field(v: Bytes, pos: Int, count: Int) -> Int effect[Pure]
  if pos < 0 || count < 1 || count > 4 || pos > len(v) - count
    return -1
  end
  let mut n = 0
  let mut j = 0
  while j < count
    let d = digit_value(v[pos + j])
    if d >= 10
      return -1
    end
    n = n * 10 + d
    j = j + 1
  end
  return n
end

fn calendar(v: Bytes) -> Bool effect[Pure]
  let mut p = 0
  if len(v) >= 10 && v[4] == 45 && v[7] == 45
    let year = dec_field(v, 0, 4)
    let month = dec_field(v, 5, 2)
    let day = dec_field(v, 8, 2)
    if year < 0 || month < 1 || month > 12 || day < 1
      return false
    end
    let monthdays = hex"1f1c1f1e1f1e1f1f1e1f1e1f"
    let mut limit = monthdays[month - 1]
    if month == 2 && year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
      limit = limit + 1
    end
    if day > limit
      return false
    end
    if len(v) == 10
      return true
    end
    if v[10] != 84 && v[10] != 116 && v[10] != 32
      return false
    end
    p = 11
  end
  if p + 8 > len(v) || v[p + 2] != 58 || v[p + 5] != 58
    return false
  end
  let h = dec_field(v, p, 2)
  let m = dec_field(v, p + 3, 2)
  let s = dec_field(v, p + 6, 2)
  if h < 0 || h > 23 || m < 0 || m > 59 || s < 0 || s > 59
    return false
  end
  let mut j = p + 8
  if j < len(v) && v[j] == 46
    j = j + 1
    let start = j
    while j < len(v) && digit_value(v[j]) < 10
      j = j + 1
    end
    if start == j
      return false
    end
  end
  if j == len(v)
    return true
  end
  if p == 0
    return false
  end
  if j + 1 == len(v)
    return v[j] == 90 || v[j] == 122
  end
  if j + 6 != len(v) || v[j] != 43 && v[j] != 45 || v[j + 3] != 58
    return false
  end
  let oh = dec_field(v, j + 1, 2)
  let om = dec_field(v, j + 4, 2)
  return oh >= 0 && oh <= 23 && om >= 0 && om < 60
end

fn num_kind(v: Bytes) -> Int effect[Pure]
  if len(v) == 0 || len(v) > 128
    return 0
  end
  let mut i = 0
  let mut base = 10
  if v[0] == 43 || v[0] == 45
    i = 1
  end
  let t = take(v, i, len(v) - i)
  if view_equal(t, hex"696e66") || view_equal(t, hex"6e616e")
    return 4
  end
  if i == 0 && len(v) > 2 && v[0] == 48
    if v[1] == 120
      base = 16
    end
    if v[1] == 111
      base = 8
    end
    if v[1] == 98
      base = 2
    end
    if base != 10
      i = 2
    end
  end
  if i >= len(v)
    return 0
  end
  let mut n = 0
  let mut part = 0
  let mut prev = false
  let mut total = 0
  let mut overflow = false
  let leading = base == 10 && v[i] == 48
  while i < len(v)
    let b = v[i]
    let d = digit_value(b)
    if d < base
      if part == 0 && leading && n > 0
        return 0
      end
      if part == 0
        if total > (9223372036854775807 - d) / base
          if !overflow && v[0] == 45 && i + 1 == len(v) && total == 922337203685477580 && d == 8
            return 3
          end
          overflow = true
        else
          total = total * base + d
        end
      end
      n = n + 1
      prev = true
    else
      if !prev
        return 0
      end
      prev = false
      if b == 95
        if i + 1 == len(v) || digit_value(v[i + 1]) >= base
          return 0
        end
      else
        if base != 10
          return 0
        end
        if b == 46 && part == 0
          part = 1
        else
          if b != 69 && b != 101 || part == 2
            return 0
          end
          part = 2
          if i + 1 < len(v) && (v[i + 1] == 43 || v[i + 1] == 45)
            i = i + 1
          end
        end
      end
    end
    i = i + 1
  end
  if !prev || part == 0 && overflow
    return 0
  end
  if part > 0
    return 4
  end
  return 3
end
