module synthesis
import spectra

fn l3_cosines(n: Int) -> Bytes effect[Pure]
  let mut out = hex""
  let mut i = 0
  while i < 2*n
    let mut k = i
    if k > n
      k = k-2*n
    end
    let angle = int_to_float(k)*3.141592653589793/int_to_float(n)
    let mut term = 1.0
    let mut total = 1.0
    let mut j = 2
    while j <= 26
      term = term*(0.0-angle*angle)/int_to_float(j*(j-1))
      total = total+term
      j = j+2
    end
    out = cat(out,pack_sample(total))
    i = i+1
  end
  return out
end

fn l3_alias(a: Bytes,k: Int,typ: Int) -> Float effect[Pure]
  let v = sample_at(a,k)
  let f = k%18
  if typ == 2 || f == 8 || f == 9
    return v
  end
  let mut edge = k-f
  if f >= 10
    edge = edge+18
  end
  if edge == 0 || edge == 576 || (typ == 4 && edge != 18)
    return v
  end
  let cs = [857492926,881741997,949628649,983314592,995517816,999160558,999899195,999993155]
  let ca = [514495755,471731969,313377454,181913200,94574219,40955887,14198569,3699975]
  let mut j = f
  let mut sign = -1
  if f >= 10
    j = 17-f
    sign = 1
  end
  return (v*int_to_float(cs[j])+sample_at(a,2*edge-1-k)*int_to_float(sign*ca[j]))/1000000000.0
end
fn l3_window(c: Bytes,i: Int,t: Int) -> Float effect[Pure]
  if t == 1 && i >= 18
    if i < 24
      return 1.0
    end
    if i >= 30
      return 0.0
    end
    return sample_at(c,(33+144-6*(i-18))%144)
  end
  if t == 3 && i < 18
    if i < 6
      return 0.0
    end
    if i >= 12
      return 1.0
    end
    return sample_at(c,33-6*(i-6))
  end
  return sample_at(c,(179-2*i)%144)
end

# One subband. Mixed blocks begin with two long subbands.
fn hybrid_band(a: Bytes,sb: Int,typ: Int,c: Bytes) -> Bytes effect[Pure]
  let mut t = typ
  if t == 4
    t = 0
    if sb >= 2
      t = 2
    end
  end
  let mut data = hex""
  let mut j = 0
  let mut active = false
  while j < 18
    let v = l3_alias(a,sb*18+j,typ)
    if v != 0.0
      active = true
    end
    data = cat(data,pack_sample(v))
    j = j+1
  end
  if !active
    return hex""
  end
  let mut out = hex""
  let mut i = 0
  while i < 36
    let mut sum = 0.0
    if t == 2
      let mut w = 0
      while w < 3
        let n = i-6-6*w
        if n >= 0 && n < 12
          let mut sub = 0.0
          j = 0
          while j < 6
            sub = sub+sample_at(data,j*3+w)*sample_at(c,(3*(2*n+7)*(2*j+1))%144)
            j = j+1
          end
          sum = sum+sub*sample_at(c,(177-6*n)%144)
        end
        w = w+1
      end
    else
      j = 0
      while j < 18
        sum = sum+sample_at(data,j)*sample_at(c,((2*i+19)*(2*j+1))%144)
        j = j+1
      end
      sum = sum*l3_window(c,i,t)
    end
    out = cat(out,pack_sample(sum))
    i = i+1
  end
  return out
end

fn hybrid(a: Bytes,typ: Int,prev: Bytes,c: Bytes) -> Bytes effect[Pure]
  let mut samples = hex""
  let mut tail = hex""
  let mut sb = 0
  while sb < 32
    let band = hybrid_band(a,sb,typ,c)
    let mut j = 0
    let mut row = hex""
    while j < 18
      let mut v = 0.0
      if len(prev) != 0
        v = sample_at(prev,sb*18+j)
      end
      if len(band) > 0
        v = v+sample_at(band,j)
      end
      if sb%2 == 1 && j%2 == 1
        v = 0.0-v
      end
      row = cat(row,pack_sample(v))
      j = j+1
    end
    samples = cat(samples,row)
    if len(band) == 0
      tail = cat(tail,silence18())
    else
      tail = cat(tail,take(band,108,108))
    end
    sb = sb+1
  end
  return cat(samples,tail)
end

fn silence18() -> Bytes effect[Pure]
  let mut r = hex""
  while len(r) < 108
    r = cat(r,hex"000000000080")
  end
  return r
end
fn poly_row(a: Bytes,time: Int,c: Bytes) -> Bytes effect[Pure]
  let mut r = hex""
  let mut i = 0
  while i < 64
    let mut j = 0
    let mut sum = 0.0
    while j < 32
      sum = sum+sample_at(a,18*j+time)*sample_at(c,((16+i)*(2*j+1))%128)
      j = j+1
    end
    r = cat(r,pack_sample(sum))
    i = i+1
  end
  return r
end
fn poly_sample(v: Bytes,i: Int) -> Bytes effect[Pure]
  let d = synth_half()
  let mut k = 0
  let mut total = 0.0
  while k < 16 && (k+1)*384 <= len(v)
    let mut j = k*32+i
    let mut sign = 1
    if j > 256
      j = 512-j
      if j%64 != 0
        sign = -1
      end
    end
    let mut weight = rd(d,4*j,4)
    if weight >= 2147483648
      weight = weight-4294967296
    end
    let x = sample_at(v,64*k+32*(k%2)+i)
    total = total+x*int_to_float(weight*sign)
    k = k+1
  end
  let mut value = float_to_int(total*0.5+0.5)
  if total < 0.0
    value = float_to_int(total*0.5-0.5)
  end
  if value < -32768
    value = -32768
  end
  if value > 32767
    value = 32767
  end
  return le(65536+value,2)
end

# History is the overlap tail then the previous 15 matrix rows.
fn layer3_pcm(a: Bytes,typ: Int,history: Bytes,c: Bytes,poly: Bytes) -> Bytes effect[Pure]
  let sub = hybrid(a,typ,take(history,0,3456),c)
  let mut v = take(history,3456,5760)
  let mut samples = hex""
  let mut j = 0
  while j < 18
    if len(v) > 5760
      v = take(v,0,5760)
    end
    v = cat(poly_row(sub,j,poly),v)
    let mut i = 0
    let mut row = hex""
    while i < 32
      row = cat(row,poly_sample(v,i))
      i = i+1
    end
    samples = cat(samples,row)
    j = j+1
  end
  return cat(samples,cat(take(sub,3456,3456),take(v,0,5760)))
end
