# SPDX-License-Identifier: Apache-2.0
module color
import "std.media.jpeg"

fn jclip(x: Int) -> Int effect[Pure]
  if x < 0
    return 0
  end
  if x > 255
    return 255
  end
  return x
end
fn jround(x: Int, d: Int) -> Int effect[Pure]
  if x < 0
    return 0 - ((0 - x + d / 2) / d)
  end
  return (x + d / 2) / d
end

# Orthonormal DCT basis scaled by 16384 before the factor of two.
fn jb(u: Int, x: Int) -> Int effect[Pure]
  if u == 0
    return 11585
  end
  let mut a = ((2 * x + 1) * u) % 32
  if a > 16
    a = 32 - a
  end
  let mut sign = 1
  if a > 8
    a = 16 - a
    sign = -1
  end
  let v = hex"40003ec53b2135372d41238e187e0c7c0000"
  return sign * (v[2*a]*256+v[2*a+1])
end

fn jzig() -> Bytes effect[Pure]
  return hex"000108100902030a11182019120b04050c131a21283029221b140d06070e151c232a313839322b241d160f171e252c333a3b342d261f272e353c3d362f373e3f"
end

fn jtransform(a: Bytes, q: Bytes, inv: Bool) -> Bytes effect[Pure]
  let z = jzig()
  let mut out = hex""
  let mut i = 0
  while i < 64
    let mut total = 0
    let mut k = 0
    while k < 64
      let mut x = k
      let mut f = z[i]
      let mut sample = a[k] - 128
      if inv
        x = i
        f = z[k]
        sample = (a[k*2] * 256 + a[k*2+1] - 32768) * q[k]
      end
      if sample != 0
        total = total + sample * jb(f % 8,x % 8) * jb(f / 8,x / 8)
      end
      k = k + 1
    end
    if inv
      out = cat(out, oct(jclip(128 + jround(total,1073741824))))
    else
      out = cat(out, be(32768 + jround(total,1073741824 * q[i]),2))
    end
    i = i + 1
  end
  return out
end

fn jdecode(a: Bytes, pos: Int, dc: Bytes, ac: Bytes, pred: Int) -> Bytes effect[Pure]
  let mut p = pos
  let mut vals = hex""
  while len(vals) < 128
    let mut t = ac
    if len(vals) == 0
      t = dc
    end
    let sym = jpeg_symbol(a,p,t)
    if sym < 0
      return hex""
    end
    p = sym / 256
    let run = sym % 256 / 16
    let size = sym % 16
    if len(vals) == 0
      if run != 0 || size > 11
        return hex""
      end
    else
      if size > 10 || (size == 0 && run != 0 && run != 15)
        return hex""
      end
      if size == 0 && run == 0
        while len(vals) < 128
          vals = cat(vals, hex"8000")
        end
        return cat(be(p,4),vals)
      end
      let mut i = 0
      while i < run
        vals = cat(vals,hex"8000")
        i = i + 1
      end
    end
    let mut delta = 0
    if size > 0
      delta = msb(a,p,size)
      if delta < 0
        return hex""
      end
      if delta < powtwo(size-1)
        delta = delta + 1 - powtwo(size)
      end
      p = p + size
    end
    if len(vals) == 0
      delta = delta + pred
    end
    if delta < -2047 || delta > 2047 || len(vals) >= 128
      return hex""
    end
    vals = cat(vals,be(32768+delta,2))
  end
  return cat(be(p,4),vals)
end

fn jrgb(y: Int, u: Int, v: Int) -> Bytes effect[Pure]
  let r = y + jround(91881*v,65536)
  let g = y - jround(22554*u+46802*v,65536)
  let b = y + jround(116130*u,65536)
  return cat(oct(jclip(r)),cat(oct(jclip(g)),oct(jclip(b))))
end

# Table records are length prefixed. Last definition wins.
fn jtable(t: Bytes, kind: Int) -> Bytes effect[Pure]
  let mut i = 0
  let mut found = hex""
  while i < len(t)
    let n = rb(t,i,2)
    if t[i+2] == kind
      found = take(t,i+3,n)
    end
    i = i + n + 3
  end
  return found
end

fn jpeg_rgb(a: Bytes) -> Bytes effect[Pure]
  if len(a) > 1048576 || rb(a,0,2) != 65496
    return hex""
  end
  let mut p = 2
  let mut tables = hex""
  let mut frame = hex""
  let mut scan = hex""
  let mut ri = 0
  while len(scan) == 0
    let id = rb(a,p,2)
    let n = rb(a,p+2,2)
    if n < 2 || p + n + 2 > len(a)
      return hex""
    end
    let v = take(a,p+4,n-2)
    p = p + n + 2
    if id == 65472
      if len(frame) != 0 || n != 17 || v[0] != 8 || v[5] != 3 || (v[7] != 17 && v[7] != 34) || v[10] != 17 || v[13] != 17
        return hex""
      end
      frame = v
    else if id == 65498
      if len(frame) != 15 || n != 12 || v[0] != 3 || rb(v,7,3) != 16128
        return hex""
      end
      scan = v
    else if id == 65501
      if n != 4
        return hex""
      end
      ri = rb(v,0,2)
    else if id == 65499 || id == 65476
      let mut k = 0
      while k < len(v)
        let mut tag = v[k]
        let mut count = 64
        if id == 65499
          if tag > 3 || k+65 > len(v)
            return hex""
          end
          let mut x = 1
          while x <= 64
            if v[k+x] == 0
              return hex""
            end
            x = x + 1
          end
          tag = tag + 32
        else
          if tag > 19 || tag % 16 > 3 || k+17 > len(v)
            return hex""
          end
          count = 16
          let mut x = 1
          while x <= 16
            count = count + v[k+x]
            x = x + 1
          end
          if count <= 16 || count > 272 || k+1+count > len(v)
            return hex""
          end
        end
        tables = cat(tables,cat(be(count,2),cat(oct(tag),take(v,k+1,count))))
        if len(tables) > 4096
          return hex""
        end
        k = k + count + 1
      end
    else if (id < 65504 || id > 65519) && id != 65534
      return hex""
    end
  end
  let w = rb(frame,3,2)
  let h = rb(frame,1,2)
  if w*h < 1 || w*h > 65536
    return hex""
  end
  let sub = frame[7] / 16
  let side = sub * 8
  let nx = (w+side-1)/side
  let cells = nx*((h+side-1)/side)
  let mut out = hex""
  let mut row = hex""
  let mut cell = 0
  let mut rst = 0
  while cell < cells
    let mut data = hex""
    let mut start = p
    while p < len(a) && (a[p] != 255 || rb(a,p,2) == 65280)
      if a[p] == 255
        data = cat(data,take(a,start,p-start+1))
        p = p + 1
        start = p + 1
      end
      p = p + 1
    end
    data = cat(data,take(a,start,p-start))
    let mut pos = 0
    let mut dy = 0
    let mut du = 0
    let mut dv = 0
    let mut endcell = cells
    if ri > 0 && cell+ri < cells
      endcell = cell + ri
    end
    while cell < endcell
      let mut blocks = hex""
      let mut b = 0
      while b < sub*sub+2
        let mut c = 0
        let mut pred = dy
        if b == sub*sub
          c = 1
          pred = du
        else if b > sub*sub
          c = 2
          pred = dv
        end
        let sel = scan[2+2*c]
        let qi = frame[8+3*c]
        if scan[1+2*c] != frame[6+3*c] || qi > 3 || sel / 16 > 3 || sel % 16 > 3
          return hex""
        end
        let q = jtable(tables,32+qi)
        let vals = jdecode(data,pos,jtable(tables,sel/16),jtable(tables,16+sel%16),pred)
        if len(q) != 64 || len(vals) != 132
          return hex""
        end
        pos = rb(vals,0,4)
        let dc = rb(vals,4,2) - 32768
        if c == 0
          dy = dc
        else if c == 1
          du = dc
        else
          dv = dc
        end
        blocks = cat(blocks,jtransform(take(vals,4,128),q,true))
        b = b + 1
      end
      row = cat(row,blocks)
      cell = cell + 1
      if cell % nx == 0
        let mut y = 0
        while y < side && (cell/nx-1)*side+y < h
          let mut x = 0
          let mut line = hex""
          while x < w
            let base = x/side*(side*side+128)
            let luma = base + (y/8*sub+x%side/8)*64 + y%8*8 + x%8
            let uv = base + side*side + y/sub*8 + x%side/sub
            line = cat(line,jrgb(row[luma],row[uv]-128,row[uv+64]-128))
            x = x + 1
          end
          out = cat(out,line)
          y = y + 1
        end
        row = hex""
      end
    end
    let pad = len(data)*8-pos
    if pad < 0 || pad > 7 || msb(data,pos,pad) != powtwo(pad)-1
      return hex""
    end
    if cell < cells
      if rb(a,p,2) != 65488+rst
        return hex""
      end
      p = p + 2
      rst = (rst+1)%8
    end
  end
  if p+2 != len(a) || rb(a,p,2) != 65497
    return hex""
  end
  return out
end

# Standard canonical length counts and symbols, fixed quality 91 quantizers.
fn jheaders() -> Bytes effect[Pure]
  return hex"ffd8ffe000104a46494600010100000100010000ffdb00430003020203020203030203030303030407050404040409060705070a090b0b0a090a0a0c0d110e0c0c100c0a0a0e140f1011121313130b0e141614121611121312ffdb00430103030304040408050508120c0a0c1212121212121212121212121212121212121212121212121212121212121212121212121212121212121212121212121212"
end
fn jhuff() -> Bytes effect[Pure]
  return hex"ffc4001f0000010501010101010100000000000000000102030405060708090a0bffc400b5100002010303020403050504040000017d01020300041105122131410613516107227114328191a1082342b1c11552d1f02433627282090a161718191a25262728292a3435363738393a434445464748494a535455565758595a636465666768696a737475767778797a838485868788898a92939495969798999aa2a3a4a5a6a7a8a9aab2b3b4b5b6b7b8b9bac2c3c4c5c6c7c8c9cad2d3d4d5d6d7d8d9dae1e2e3e4e5e6e7e8e9eaf1f2f3f4f5f6f7f8f9faffc4001f0100030101010101010101010000000000000102030405060708090a0bffc400b51100020102040403040705040400010277000102031104052131061241510761711322328108144291a1b1c109233352f0156272d10a162434e125f11718191a262728292a35363738393a434445464748494a535455565758595a636465666768696a737475767778797a82838485868788898a92939495969798999aa2a3a4a5a6a7a8a9aab2b3b4b5b6b7b8b9bac2c3c4c5c6c7c8c9cad2d3d4d5d6d7d8d9dae2e3e4e5e6e7e8e9eaf2f3f4f5f6f7f8f9fa"
end

fn jbits(v: Int, size: Int) -> Bytes effect[Pure]
  let mut i = size
  let mut r = hex""
  while i > 0
    i = i - 1
    r = cat(r,oct(v/powtwo(i)%2))
  end
  return r
end
fn jcode(t: Bytes, run: Int, value: Int) -> Bytes effect[Pure]
  let mut size = 0
  let mut v = value
  if value < 0
    v = 0 - value
  end
  while v > 0
    size = size + 1
    v = v / 2
  end
  v = value
  if value < 0
    v = powtwo(size)-1+value
  end
  let mut code = 0
  let mut i = 0
  let mut k = 16
  while i < 16
    let mut j = 0
    while j < t[i]
      if t[k] == run*16+size
        return cat(jbits(code,i+1),jbits(v,size))
      end
      k = k + 1
      j = j + 1
      code = code + 1
    end
    code = code * 2
    i = i + 1
  end
  return hex""
end

fn jblock(vals: Bytes, pred: Int, c: Int) -> Bytes effect[Pure]
  let mut offset = 0
  if c > 0
    offset = 216
  end
  let dc = take(jhuff(),offset+5,28)
  let ac = take(jhuff(),offset+38,178)
  let mut bitsout = jcode(dc,0,rb(vals,0,2)-32768-pred)
  let mut run = 0
  let mut i = 1
  while i < 64
    let v = rb(vals,2*i,2)-32768
    if v == 0
      run = run + 1
    else
      while run >= 16
        bitsout = cat(bitsout,jcode(ac,15,0))
        run = run - 16
      end
      bitsout = cat(bitsout,jcode(ac,run,v))
      run = 0
    end
    i = i + 1
  end
  if run > 0
    bitsout = cat(bitsout,jcode(ac,0,0))
  end
  return bitsout
end

fn jsample(a: Bytes,w: Int,h: Int,x: Int,y: Int,c: Int,step: Int) -> Int effect[Pure]
  let mut i = 0
  let mut total = 0
  while i < step*step
    let mut xx = x + i%step
    let mut yy = y + i/step
    if xx >= w
      xx = w-1
    end
    if yy >= h
      yy = h-1
    end
    let p = (yy*w+xx)*3
    let r = a[p]
    let g = a[p+1]
    let b = a[p+2]
    if c == 0
      return jround(19595*r+38470*g+7471*b,65536)
    else if c == 1
      total = total + 32768*b - 11059*r - 21709*g
    else
      total = total + 32768*r - 27439*g - 5329*b
    end
    i = i + 1
  end
  return jclip(128+jround(total,65536*step*step))
end

fn jpeg_color(a: Bytes,w: Int,h: Int,sub: Int,ri: Int) -> Bytes effect[Pure]
  if w < 1 || h < 1 || w > 65535 || h > 65535 || w*h > 65536 || len(a) != w*h*3 || (sub != 1 && sub != 2) || ri < 0 || ri > 65535
    return hex""
  end
  let dims = cat(be(h,2),be(w,2))
  let components = cat(hex"0301",cat(oct(17*sub),hex"00021101031101"))
  let mut out = cat(jheaders(),cat(hex"ffc0001108",cat(dims,components)))
  out = cat(out,jhuff())
  if ri > 0
    out = cat(out,cat(hex"ffdd0004",be(ri,2)))
  end
  out = cat(out,hex"ffda000c03010002110311003f00")
  let side = sub*8
  let nx = (w+side-1)/side
  let cells = nx*((h+side-1)/side)
  let mut cell = 0
  let mut rst = 0
  let mut dy = 0
  let mut du = 0
  let mut dv = 0
  let mut pending = hex""
  while cell < cells
    let mut b = 0
    while b < sub*sub+2
      let mut c = 0
      let mut pred = dy
      let mut x = cell%nx*side
      let mut y = cell/nx*side
      let mut step = 1
      let mut q = take(jheaders(),25,64)
      if b < sub*sub
        x = x + b%sub*8
        y = y + b/sub*8
      else
        step = sub
        q = take(jheaders(),94,64)
        c = b-sub*sub+1
        pred = du
        if c == 2
          pred = dv
        end
      end
      let mut samples = hex""
      let mut i = 0
      while i < 64
        samples = cat(samples,oct(jsample(a,w,h,x+i%8*step,y+i/8*step,c,step)))
        i = i + 1
      end
      let vals = jtransform(samples,q,false)
      pending = cat(pending,jblock(vals,pred,c))
      let dc = rb(vals,0,2)-32768
      if c == 0
        dy = dc
      else if c == 1
        du = dc
      else
        dv = dc
      end
      b = b + 1
    end
    cell = cell + 1
    let flush = cell == cells || (ri > 0 && cell % ri == 0)
    if flush
      pending = cat(pending,rep(1,(8-len(pending)%8)%8))
    end
    let mut i = 0
    let mut chunk = hex""
    while i+8 <= len(pending)
      let mut v = 0
      let mut k = 0
      while k < 8
        v = 2*v+pending[i+k]
        k = k + 1
      end
      chunk = cat(chunk,oct(v))
      if v == 255
        chunk = cat(chunk,hex"00")
      end
      i = i + 8
    end
    pending = take(pending,i,len(pending)-i)
    out = cat(out,chunk)
    if flush && cell < cells
      out = cat(out,be(65488+rst,2))
      rst = (rst+1)%8
      dy = 0
      du = 0
      dv = 0
    end
  end
  return cat(out,hex"ffd9")
end
