# SPDX-License-Identifier: Apache-2.0
module reservoir
import "std.media.audio"

# MPEG-1 Layer III. Extract each part2_3 span, retaining its exact bit length.
# The 12 byte record header is mode+extension, granule/channel ordinal,
# width LE16 and the raw 59 side bits left aligned in 8 bytes.
fn part_span(a: Bytes, p: Int, n: Int) -> Bytes effect[Pure]
  let mut out = hex""
  let mut i = 0
  while i < n
    let mut bitsleft = n-i
    if bitsleft > 8
      bitsleft = 8
    end
    let v = msb(a,p+i,bitsleft)
    if v < 0
      return hex""
    end
    out = cat(out,oct(v*powtwo(8-bitsleft)))
    i = i+bitsleft
  end
  return out
end

fn layer3_parts(a: Bytes) -> Bytes effect[Pure]
  let mut frame = 0
  let mut reservoir = hex""
  let mut out = hex""
  let mut previous = 0
  if len(a) > 32768
    return hex""
  end
  while frame < len(a)
    let size = mp3_bytes(a,frame)
    if size < 21
      return hex""
    end
    let mode = a[frame+3]/16
    let mut channels = 2
    let mut header = 36
    let mut q = frame*8+52
    if mode >= 12
      channels = 1
      header = 21
      q = frame*8+50
    end
    let back = msb(a,frame*8+32,9)
    if back > len(reservoir) || size < header || (len(reservoir)-back)*8 < previous
      return hex""
    end
    let stream = cat(reservoir,take(a,frame+header,size-header))
    let mut cursor = (len(reservoir)-back)*8
    let mut ordinal = 0
    while ordinal < channels*2
      let width = msb(a,q,12)
      let pairs = msb(a,q+12,9)
      let split = msb(a,q+33,1)
      if pairs > 288 || cursor+width > len(stream)*8 || (split == 1 && msb(a,q+34,2) == 0)
        return hex""
      end
      let mut t = 0
      while t < 3-split
        let book = msb(a,q+34+split*3+t*5,5)
        if book == 4 || book == 14
          return hex""
        end
        t = t+1
      end
      let prefix = cat(cat(oct(mode),oct(ordinal)),le(width,2))
      let record = cat(part_span(a,q,59),part_span(stream,cursor,width))
      out = cat(out,cat(prefix,record))
      q = q+59
      cursor = cursor+width
      ordinal = ordinal+1
    end
    let mut discard = 0
    if len(stream) > 511
      discard = len(stream)-511
    end
    reservoir = take(stream,discard,len(stream)-discard)
    previous = cursor-discard*8
    frame = frame+size
  end
  return out
end

# Return scale values in transmitted order and the bit offset of Huffman data.
# Long granules reuse their four SCFSI groups from the same channel.
fn layer3_scales(parts: Bytes, i: Int, reuse: Int, prior: Bytes) -> Bytes effect[Pure]
  let width = rd(parts,i+2,2)
  if i < 0 || width < 0 || i+12+(width+7)/8 > len(parts) || reuse < 0 || reuse > 15
    return hex""
  end
  let base = (i+4)*8
  let id = msb(parts,base+29,4)
  let first = hex"00000000030101010202020303030404"
  let second = hex"00010203000102030102030102030203"
  let short = msb(parts,base+33,1) == 1 && msb(parts,base+34,2) == 2
  let mut split = 11
  let mut count = 21
  if short
    split = 18
    count = 36
    if msb(parts,base+36,1) == 1
      split = 17
      count = 35
    end
  end
  let mut values = hex""
  let mut k = 0
  let mut pos = 0
  while k < count
    let mut group = 8
    if k >= 16
      group = 1
    else if k >= 11
      group = 2
    else if k >= 6
      group = 4
    end
    if !short && (reuse & group) != 0
      if len(prior) != 23
        return hex""
      end
      values = cat(values,oct(prior[k+2]))
    else
      let mut n = first[id]
      if k >= split
        n = second[id]
      end
      if pos+n > width
        return hex""
      end
      values = cat(values,oct(msb(parts,(i+12)*8+pos,n)))
      pos = pos+n
    end
    k = k+1
  end
  return cat(le(pos,2),values)
end
