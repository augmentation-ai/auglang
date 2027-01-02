# SPDX-License-Identifier: Apache-2.0
module document
import "std.formats"

fn tc(a: Bytes,i: Int) -> Int effect[Pure]
  if i < 0 || i >= len(a)
    return -1
  end
  return a[i]
end
fn tskip(a: Bytes,start: Int,lines: Bool) -> Int effect[Pure]
  let mut i = start
  while i < len(a)
    if blank(a[i]) || (lines && (a[i] == 10 || a[i] == 13))
      i = i+1
    else if lines && a[i] == 35
      while i < len(a) && a[i] != 10
        i = i+1
      end
    else
      return i
    end
  end
  return i
end
fn tchar(x: Int) -> Bytes effect[Pure]
  if x < 128
    return oct(x)
  end
  let last = oct(128+x%64)
  if x < 2048
    return cat(oct(192+x/64),last)
  end
  let tail = cat(oct(128+x/64%64),last)
  if x < 65536
    return cat(oct(224+x/4096),tail)
  end
  return cat(oct(240+x/262144),cat(oct(128+x/4096%64),tail))
end

# End offset followed by decoded bytes. Empty return signals failure.
fn tstring(a: Bytes,start: Int,key: Bool) -> Bytes effect[Pure]
  let q = a[start]
  let multi = !key && tc(a,start+1) == q && tc(a,start+2) == q
  let mut i = start+1
  if multi
    i = i+2
    if tc(a,i) == 13
      i = i+1
    end
    if tc(a,i) == 10
      i = i+1
    end
  end
  let mut out = hex""
  let mut span = i
  while i < len(a)
    let c = a[i]
    if c == q
      let mut n = 1
      while multi && tc(a,i+n) == q
        n = n+1
      end
      if n > 5
        return hex""
      end
      if !multi || n >= 3
        let mut stop = i
        if multi
          stop = i+n-3
        end
        return cat(le(i+n,2),cat(out,take(a,span,stop-span)))
      end
      i = i+n
    else if c == 92 && q == 34
      out = cat(out,take(a,span,i-span))
      i = i+1
      let esc = tc(a,i)
      if esc == 117 || esc == 85
        let mut n = 4
        if esc == 85
          n = 8
        end
        let mut x = 0
        while n > 0
          i = i+1
          if i >= len(a) || digit_value(a[i]) >= 16
            return hex""
          end
          x = x*16+digit_value(a[i])
          n = n-1
        end
        if x > 1114111 || (x >= 55296 && x <= 57343)
          return hex""
        end
        out = cat(out,tchar(x))
        i = i+1
      else if multi && (blank(esc) || esc == 10 || esc == 13)
        i = tskip(a,i,false)
        if tc(a,i) != 10 && tc(a,i) != 13
          return hex""
        end
        while i < len(a) && (blank(a[i]) || a[i] == 10 || a[i] == 13)
          i = i+1
        end
      else
        let from = hex"225c62746e6672"
        let to = hex"225c08090a0c0d"
        let mut j = 0
        while j < 7 && from[j] != esc
          j = j+1
        end
        if j == 7
          return hex""
        end
        out = cat(out,oct(to[j]))
        i = i+1
      end
      span = i
    else
      if !multi && (c == 10 || c == 13)
        return hex""
      end
      i = i+1
    end
  end
  return hex""
end

# Directory entries are tag, parent identity, byte count and canonical key.
# References use byte offsets + 1. Array headers create new identities.
fn tdeclare(a: Bytes,start: Int,dir: Bytes,base: Int,mode: Int) -> Bytes effect[Pure]
  let mut parent = base
  let mut d = dir
  let mut i = start
  while i < len(a)
    let mut name = hex""
    if a[i] == 34 || a[i] == 39
      let token = tstring(a,i,true)
      if len(token) < 2
        return hex""
      end
      name = take(token,2,len(token)-2)
      i = rd(token,0,2)
    else
      let first = i
      while i < len(a) && ((a[i]>=65 && a[i]<=90) || (a[i]>=97 && a[i]<=122) || (a[i]>=48 && a[i]<=57) || a[i] == 95 || a[i] == 45)
        i = i+1
      end
      if i == first
        return hex""
      end
      name = take(a,first,i-first)
    end
    i = tskip(a,i,false)
    let dot = tc(a,i) == 46
    let mut pos = 0
    let mut old = 0
    let mut id = 0
    while pos < len(d)
      let n = rd(d,pos+3,2)
      if rd(d,pos+1,2) == parent && n == len(name) && view_equal(view_slice(d,pos+5,n),name)
        old = d[pos]
        id = pos+1
      end
      pos = pos+5+n
    end
    let mut tag = mode
    if dot
      tag = 4
      if mode == 1
        tag = 5
      end
      if old == 1 || (mode == 1 && (old == 2 || old == 3))
        return hex""
      end
    else if old != 0 && !(mode == 3 && old == 3) && !(mode == 2 && old == 4)
      return hex""
    end
    if old == 0 || (!dot && mode == 3)
      id = len(d)+1
      d = cat(d,cat(oct(tag),cat(le(parent,2),cat(le(len(name),2),name))))
    else if old == 4 && tag != 4
      d = cat(take(d,0,id-1),cat(oct(tag),take(d,id,len(d)-id)))
    end
    if len(d) > 32768
      return hex""
    end
    parent = id
    if !dot
      return cat(le(i,2),cat(le(id,2),d))
    end
    i = tskip(a,i+1,false)
  end
  return hex""
end

fn tvalue(a: Bytes,start: Int,depth: Int) -> Int effect[Pure]
  if depth > 48 || start >= len(a)
    return -1
  end
  let c = a[start]
  if c == 34 || c == 39
    return rd(tstring(a,start,false),0,2)
  end
  if c == 91 || c == 123
    let array = c == 91
    let mut i = tskip(a,start+1,array)
    let mut keys = hex""
    if tc(a,i) == c+2
      return i+1
    end
    while i < len(a)
      if !array
        let path = tdeclare(a,i,keys,0,1)
        if len(path) < 4
          return -1
        end
        keys = take(path,4,len(path)-4)
        i = rd(path,0,2)
        if tc(a,i) != 61
          return -1
        end
        i = tskip(a,i+1,false)
      end
      i = tvalue(a,i,depth+1)
      if i < 0
        return -1
      end
      i = tskip(a,i,array)
      if tc(a,i) == c+2
        return i+1
      end
      if tc(a,i) != 44
        return -1
      end
      i = tskip(a,i+1,array)
      if array && tc(a,i) == 93
        return i+1
      end
    end
    return -1
  end
  let mut p = start
  while p < len(a) && a[p] != 10 && a[p] != 13 && a[p] != 35 && a[p] != 44 && a[p] != 93 && a[p] != 125
    if blank(a[p]) && !(p-start == 10 && a[p] == 32 && a[start+4] == 45 && tc(a,p+3) == 58)
      let v = take(a,start,p-start)
      if scalar_kind(v) == 0
        return -1
      end
      return p
    end
    p = p+1
  end
  if scalar_kind(take(a,start,p-start)) == 0
    return -1
  end
  return p
end

# Lossless syntax records. Each statement stores tag, leading trivia length,
# key length, separator length and value length followed by the raw spans.
fn toml_document(a: Bytes) -> Bytes effect[Pure]
  if len(a) > 16384 || !valid_text(a)
    return hex""
  end
  let mut i = 0
  while i < len(a)
    let x = a[i]
    if x == 127 || (x < 32 && !blank(x) && x != 10 && x != 13) || (x == 13 && tc(a,i+1) != 10)
      return hex""
    end
    i = i+1
  end
  let mut dir = hex""
  let mut base = 0
  let mut out = hex"544f4d31"
  let mut last = 0
  i = tskip(a,0,true)
  while i < len(a)
    let mut mode = 1
    if a[i] == 91
      mode = 2
      if tc(a,i+1) == 91
        mode = 3
      end
    end
    let start = tskip(a,i+mode-1,false)
    let mut scope = base
    if mode != 1
      scope = 0
    end
    let path = tdeclare(a,start,dir,scope,mode)
    if len(path) < 4
      return hex""
    end
    dir = take(path,4,len(path)-4)
    i = rd(path,0,2)
    let stop = i
    let mut val = i
    if mode == 1
      if tc(a,i) != 61
        return hex""
      end
      val = tskip(a,i+1,false)
      i = tvalue(a,val,0)
      if i < 0
        return hex""
      end
    else
      if tc(a,i) != 93 || (mode == 3 && tc(a,i+1) != 93)
        return hex""
      end
      base = rd(path,2,2)
      i = i+mode-1
      val = i
    end
    let lens = cat(le(start-last,2),cat(le(stop-start,2),cat(le(val-stop,2),le(i-val,2))))
    out = cat(out,cat(oct(mode),cat(lens,take(a,last,i-last))))
    last = i
    i = tskip(a,i,false)
    if i < len(a) && a[i] != 10 && a[i] != 13 && a[i] != 35
      return hex""
    end
    i = tskip(a,i,true)
  end
  return cat(out,cat(hex"00",take(a,last,len(a)-last)))
end

fn toml_render(tree: Bytes) -> Bytes effect[Pure]
  if len(tree) < 5 || len(tree) > 65536 || rb(tree,0,4) != rb(hex"544f4d31",0,4)
    return hex""
  end
  let mut i = 4
  let mut out = hex""
  while i < len(tree) && tree[i] != 0
    if i+9 > len(tree)
      return hex""
    end
    let n = rd(tree,i+1,2)+rd(tree,i+3,2)+rd(tree,i+5,2)+rd(tree,i+7,2)
    i = i+9
    if i+n > len(tree) || len(out)+n > 16384
      return hex""
    end
    out = cat(out,take(tree,i,n))
    i = i+n
  end
  if i >= len(tree)
    return hex""
  end
  out = cat(out,take(tree,i+1,len(tree)-i-1))
  if !view_equal(toml_document(out),tree)
    return hex""
  end
  return out
end
