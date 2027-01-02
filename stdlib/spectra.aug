module spectra
import huff

# Biased little-endian Q36 between transforms. The 48-bit container
# has headroom for 2048 times full scale before clipping.
fn pack_sample(x: Float) -> Bytes effect[Pure]
  if x < -2048.0
    return hex"000000000000"
  end
  if x >= 2048.0
    return hex"ffffffffffff"
  end
  return le(140737488355328+float_to_int(x*68719476736.0),6)
end
fn sample_at(a: Bytes,n: Int) -> Float effect[Pure]
  let i = n*6
  let lo = a[i]+256*a[i+1]+65536*a[i+2]
  let hi = a[i+3]+256*a[i+4]+65536*a[i+5]-8388608
  return int_to_float(lo+16777216*hi)/68719476736.0
end

fn l3_gain(quarter: Int) -> Float effect[Pure]
  let mut q = quarter
  let mut value = 1.0
  while q < 0
    value = value*0.5
    q = q+4
  end
  while q >= 4
    value = value*2.0
    q = q-4
  end
  while q > 0
    value = value*1.189207115002721
    q = q-1
  end
  return value
end
fn dequant(x: Int,gain: Float) -> Float effect[Pure]
  if x == 0
    return 0.0
  end
  let mut a = int_to_float(x)
  if x < 0
    a = 0.0-a
  end
  let mut root = 1.0
  while root*root*root < a
    root = root*2.0
  end
  let mut i = 0
  while i < 7
    root = (2.0*root+a/(root*root))/3.0
    i = i+1
  end
  return int_to_float(x)*root*gain
end

fn window_type(a: Bytes,off: Int) -> Int effect[Pure]
  let p = (off+4)*8
  if msb(a,p+33,1) == 0
    return 0
  end
  if msb(a,p+34,3) == 5
    return 4
  end
  return msb(a,p+34,2)
end
fn l3_nonzero(raw: Bytes,lo: Int,hi: Int) -> Bool effect[Pure]
  let mut i = lo
  while i < hi
    if raw[2*i] != 128 || raw[2*i+1] != 0
      return true
    end
    i = i+1
  end
  return false
end

# Reorder short windows into interleaved frequency bins. Intensity
# decisions use the highest coded band independently for each window.
fn l3_spectrum(a: Bytes,off: Int,scales: Bytes,rate: Int,intensity: Bool) -> Bytes effect[Pure]
  let raw = spectral(a,off,scales,rate)
  if len(raw) != 1152
    return hex""
  end
  let p = (off+4)*8
  let global = msb(a,p+21,8)-210
  let factor = 2+msb(a,p+57,1)*2
  let typ = window_type(a,off)
  let pre = hex"00000000000000000000000101010102020303030200"
  let mut out = hex""
  let mut positions = hex""
  let mut band = 0
  let mut longcount = 22
  if typ == 2
    longcount = 0
  end
  if typ == 4
    longcount = 8
  end
  while band < longcount
    let mut sf = 0
    if band < 21
      sf = scales[2+band]
    end
    let gain = l3_gain(global-factor*(sf+pre[band]*msb(a,p+56,1)))
    let mut i = long_band(rate,band)
    let stop = long_band(rate,band+1)
    let mut pos = 7
    if intensity && !l3_nonzero(raw,i,576)
      pos = sf
      if band == 21
        pos = scales[22]
      end
    end
    positions = cat(positions,rep(pos,stop-i))
    let mut chunk = hex""
    while i < stop
      chunk = cat(chunk,pack_sample(dequant(raw[2*i]*256+raw[2*i+1]-32768,gain)))
      i = i+1
    end
    out = cat(out,chunk)
    band = band+1
  end
  if typ == 2 || typ == 4
    band = 0
    if typ == 4
      band = 3
    end
    while band < 13
      let low = short_band(rate,band)
      let width = short_band(rate,band+1)-low
      let mut chunk = hex""
      let mut tags = hex""
      let mut w = 0
      while w < 3
        let mut ix = 2+3*band+w
        if typ == 4
          ix = ix-1
        end
        let mut sf = 0
        if band < 12
          sf = scales[ix]
        end
        let gain = l3_gain(global-8*msb(a,p+47+3*w,3)-factor*sf)
        let mut pos = 7
        if intensity
          let mut j = band
          while j < 13
            let begin = short_band(rate,j)
            let size = short_band(rate,j+1)-begin
            if l3_nonzero(raw,3*begin+w*size,3*begin+(w+1)*size)
              j = 14
            else
              j = j+1
            end
          end
          if j == 13
            pos = sf
            if band == 12
              pos = scales[ix-3]
            end
          end
        end
        tags = cat(tags,oct(pos))
        let mut i = 0
        while i < width
          let k = 2*(3*low+w*width+i)
          chunk = cat(chunk,pack_sample(dequant(raw[k]*256+raw[k+1]-32768,gain)))
          i = i+1
        end
        w = w+1
      end
      let mut i = 0
      let mut arranged = hex""
      while i < width
        arranged = cat(arranged,cat(take(chunk,i*6,6),cat(take(chunk,(i+width)*6,6),take(chunk,(i+2*width)*6,6))))
        positions = cat(positions,tags)
        i = i+1
      end
      out = cat(out,arranged)
      band = band+1
    end
  end
  return cat(out,positions)
end

fn l3_stereo(l: Bytes,r: Bytes,mode: Int,ch: Int) -> Bytes effect[Pure]
  if mode < 5 || mode > 7
    if ch == 0
      return take(l,0,3456)
    end
    return take(r,0,3456)
  end
  let mut out = hex""
  let mut i = 0
  while i < 576
    let x = sample_at(l,i)
    let y = sample_at(r,i)
    let mut v = x
    if ch == 1
      v = y
    end
    let pos = r[3456+i]
    if mode%2 == 1 && pos < 7
      let ratios = [0,211324865,366025404,500000000,633974596,788675135,1000000000]
      v = x*int_to_float(ratios[pos])/1000000000.0
      if ch == 1
        v = x-v
      end
    else if mode >= 6
      v = (x+y)*0.7071067811865476
      if ch == 1
        v = (x-y)*0.7071067811865476
      end
    end
    out = cat(out,pack_sample(v))
    i = i+1
  end
  return out
end
