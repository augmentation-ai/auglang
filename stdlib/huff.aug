module huff
import tables
import reservoir

fn long_band(rate: Int,i: Int) -> Int effect[Pure]
  if rate == 1
    let x = [0,4,8,12,16,20,24,30,36,42,50,60,72,88,106,128,156,190,230,276,330,384,576]
    return x[i]
  end
  if rate == 2
    let y = [0,4,8,12,16,20,24,30,36,44,54,66,82,102,126,156,194,240,296,364,448,550,576]
    return y[i]
  end
  let z = [0,4,8,12,16,20,24,30,36,44,52,62,74,90,110,134,162,196,238,288,342,418,576]
  return z[i]
end
fn short_band(rate: Int,i: Int) -> Int effect[Pure]
  if rate == 1
    let x = [0,4,8,12,16,22,28,38,50,64,80,100,126,192]
    return x[i]
  end
  if rate == 2
    let y = [0,4,8,12,16,22,30,42,58,78,104,138,180,192]
    return y[i]
  end
  let z = [0,4,8,12,16,22,30,40,52,66,84,106,136,192]
  return z[i]
end
fn book_start(book: Int) -> Int effect[Pure]
  let start = [0,0,4,13,22,22,38,54,90,126,162,226,290,354,610,610,866]
  if book <= 16
    return start[book]
  end
  if book < 24
    return 866
  end
  if book < 32
    return 1122
  end
  return 1378
end

fn codebook_valid() -> Bool effect[Pure]
  let mut book = 1
  let lens = pair_lengths()
  let symbols = pair_order()
  while book <= 24
    if book != 4 && book != 14 && (book <= 16 || book == 24)
      let mut pos = book_start(book)
      let mut limit = book_start(book+1)
      if book >= 16
        limit = pos+256
      end
      let mut sum = 0
      while pos < limit
        let n = lens[pos]
        if n < 1 || n > 19 || sum%powtwo(19-n) != 0
          return false
        end
        let mut j = book_start(book)
        while j < pos
          if symbols[j] == symbols[pos]
            return false
          end
          j = j+1
        end
        sum = sum+powtwo(19-n)
        pos = pos+1
      end
      if sum != 524288
        return false
      end
    end
    book = book+1
  end
  return true
end

# Read a canonical pair in bitstream order. Extra magnitudes precede signs.
fn hpair(a: Bytes,p: Int,book: Int) -> Int effect[Pure]
  if book == 0
    return p*4294967296+2147516416
  end
  let lens = pair_lengths()
  let symbols = pair_order()
  let extra = hex"0102030406080a0d0405060708090b0d"
  let mut j = book_start(book)
  let mut bound = 0
  let look = msb(a,p,19)
  while j < len(lens)
    let n = lens[j]
    bound = bound+powtwo(19-n)
    if look < bound
      let mut bit = p+n
      let mut packed = 0
      let mut t = 0
      while t < 2
        let mut v = symbols[j]/16
        if t == 1
          v = symbols[j]%16
        end
        if v == 15 && book >= 16
          let more = extra[book-16]
          v = v+msb(a,bit,more)
          bit = bit+more
        end
        if v > 0
          if msb(a,bit,1) == 1
            v = 0-v
          end
          bit = bit+1
        end
        packed = packed*65536+32768+v
        t = t+1
      end
      return bit*4294967296+packed
    end
    j = j+1
  end
  return -1
end

fn count_quad(a: Bytes,start: Int,which: Int) -> Bytes effect[Pure]
  let lens = hex"01040405040605060405050605060606"
  let codes = hex"01050405060504040703060007020301"
  let mut mask = 15-msb(a,start,4)
  let mut p = start+4
  if which == 0
    mask = 0
    while mask < 16 && msb(a,start,lens[mask]) != codes[mask]
      mask = mask+1
    end
    if mask == 16
      return hex""
    end
    p = start+lens[mask]
  end
  let mut out = hex""
  let mut i = 3
  while i >= 0
    let mut x = 0
    if mask/powtwo(i)%2 == 1
      x = 1-2*msb(a,p,1)
      p = p+1
    end
    out = cat(out,be(x+32768,2))
    i = i-1
  end
  return cat(le(p,2),out)
end

fn spectral(a: Bytes,off: Int,scales: Bytes,rate: Int) -> Bytes effect[Pure]
  let total = rd(a,off+2,2)
  let raw = cat(take(a,off+12,(total+7)/8),zeros(8))
  let side = (off+4)*8
  let pairs = msb(a,side+12,9)
  let split = msb(a,side+33,1)
  let mut r1 = 36
  let mut r2 = 576
  if split == 0
    let x = msb(a,side+49,4)+1
    let y = x+msb(a,side+53,3)+1
    r1 = long_band(rate,x)
    if y <= 22
      r2 = long_band(rate,y)
    end
  end
  let mut out = hex""
  let mut p = rd(scales,0,2)
  let mut j = 0
  while j < pairs
    let mut region = 0
    if 2*j >= r1
      region = 1
    end
    if 2*j >= r2
      region = 2
    end
    let book = msb(a,side+34+3*split+5*region,5)
    let pair = hpair(raw,p,book)
    if pair < 0
      return hex""
    end
    p = pair/4294967296
    if p > total
      return hex""
    end
    out = cat(out,be(pair%4294967296,4))
    j = j+1
  end
  while p < total && len(out) <= 1144
    let q = count_quad(raw,p,msb(a,side+58,1))
    if len(q) != 10
      return hex""
    end
    p = rd(q,0,2)
    if p <= total
      out = cat(out,take(q,2,8))
    end
  end
  while len(out) < 1152
    out = cat(out,hex"8000")
  end
  return out
end
