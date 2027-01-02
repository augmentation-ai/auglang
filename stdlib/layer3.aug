module layer3
import synthesis

fn interleave(a: Bytes,b: Bytes) -> Bytes effect[Pure]
  let mut out = hex""
  let mut i = 0
  while i < 1152
    out = cat(out,cat(take(a,i,2),take(b,i,2)))
    i = i+2
  end
  return out
end

fn mp3_frames(a: Bytes) -> Bytes effect[Pure]
  let parts = layer3_parts(a)
  if len(parts) == 0
    return hex""
  end
  let c = l3_cosines(72)
  let poly = l3_cosines(64)
  let mut pcm = hex""
  let mut lh = hex""
  let mut rh = hex""
  let mut i = 0
  let mut frame = 0
  let rate = a[2]/4%4
  let stereo = a[3] < 192
  while frame < len(a)
    if rate != a[frame+2]/4%4 || stereo != (a[frame+3] < 192)
      return hex""
    end
    let mut gr = 0
    let mut ls = hex""
    let mut rs = hex""
    while gr < 2
      let mut sc = 0
      let mut rc = 0
      if gr > 0
        sc = msb(a,frame*8+46,4)
        if stereo
          sc = msb(a,frame*8+44,4)
          rc = msb(a,frame*8+48,4)
        end
      end
      let mode = parts[i]
      ls = layer3_scales(parts,i,sc,ls)
      if len(ls) == 0
        return hex""
      end
      let left = l3_spectrum(parts,i,ls,rate,false)
      let lt = window_type(parts,i)
      if len(left) != 4032
        return hex""
      end
      i = i+12+(rd(parts,i+2,2)+7)/8
      let mut right = hex""
      let mut rt = 0
      if stereo
        rs = layer3_scales(parts,i,rc,rs)
        if len(rs) == 0
          return hex""
        end
        right = l3_spectrum(parts,i,rs,rate,mode == 5 || mode == 7)
        if len(right) != 4032
          return hex""
        end
        rt = window_type(parts,i)
        i = i+12+(rd(parts,i+2,2)+7)/8
      end
      let l = layer3_pcm(l3_stereo(left,right,mode,0),lt,lh,c,poly)
      lh = take(l,1152,9216)
      if stereo
        let r = layer3_pcm(l3_stereo(left,right,mode,1),rt,rh,c,poly)
        rh = take(r,1152,9216)
        pcm = cat(pcm,interleave(l,r))
      else
        pcm = cat(pcm,take(l,0,1152))
      end
      gr = gr+1
    end
    frame = frame+mp3_bytes(a,frame)
  end
  return pcm
end

# ID3 metadata is outside the MPEG bit reservoir. Remove only complete tags.
fn mp3_pcm(input: Bytes) -> Bytes effect[Pure]
  let mut start = 0
  let mut stop = len(input)
  if rb(input,0,3) == rb(b"ID3",0,3)
    if len(input) < 10 || input[3] < 2 || input[3] > 4
      return hex""
    end
    let mut i = 6
    while i < 10
      if input[i] >= 128
        return hex""
      end
      start = start*128+input[i]
      i = i+1
    end
    start = start+10
    if input[3] == 4 && (input[5] & 16) != 0
      if rb(input,start,3) != rb(b"3DI",0,3)
        return hex""
      end
      start = start+10
    end
  end
  if stop >= 128 && rb(input,stop-128,3) == rb(b"TAG",0,3)
    stop = stop-128
  end
  if start >= stop || stop-start > 32768
    return hex""
  end
  return mp3_frames(take(input,start,stop-start))
end
