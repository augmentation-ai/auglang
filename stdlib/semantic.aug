module semantic
import document

# Flat typed tree. Header: kind, path length, payload length (two LE16s).
# Paths use LE16-length UTF-8 keys, or ffff and a LE16 array ordinal.
fn node(kind: Int,path: Bytes,value: Bytes) -> Bytes effect[Pure]
  let lengths = cat(le(len(path),2),le(len(value),2))
  return cat(oct(kind),cat(lengths,cat(path,value)))
end
fn nlen(doc: Bytes,p: Int) -> Int effect[Pure]
  return 5+rd(doc,p+1,2)+rd(doc,p+3,2)
end
fn npath(doc: Bytes,p: Int) -> Bytes effect[Pure]
  return take(doc,p+5,rd(doc,p+1,2))
end
fn lookup_node(doc: Bytes,path: Bytes) -> Int effect[Pure]
  let mut i = 0
  while i < len(doc)
    if rd(doc,i+1,2) == len(path) && view_equal(view_slice(doc,i+5,len(path)),path)
      return i
    end
    i = i+nlen(doc,i)
  end
  return -1
end
fn child_key(path: Bytes,key: Bytes) -> Bytes effect[Pure]
  return cat(path,cat(le(len(key),2),key))
end
fn child_index(path: Bytes,index: Int) -> Bytes effect[Pure]
  return cat(path,cat(hex"ffff",le(index,2)))
end
fn join_path(a: Bytes,start: Int,base: Bytes,tree: Bytes,mode: Int) -> Bytes effect[Pure]
  let mut path = base
  let mut doc = tree
  let mut p = start
  while p < len(a)
    if a[p] == 34 || a[p] == 39
      let tok = tstring(a,p,true)
      path = child_key(path,take(tok,2,len(tok)-2))
      p = rd(tok,0,2)
    else
      let b = p
      while p < len(a) && !blank(a[p]) && a[p] != 46 && a[p] != 61 && a[p] != 93
        p = p+1
      end
      path = child_key(path,take(a,b,p-b))
    end
    p = tskip(a,p,false)
    let dot = tc(a,p) == 46
    let at = lookup_node(doc,path)
    if !dot && mode == 3 && at < 0
      doc = cat(doc,node(10,path,hex""))
    end
    if (!dot && mode == 3) || (dot && at >= 0 && doc[at] == 10)
      let mut ix = 0
      while lookup_node(doc,child_index(path,ix)) >= 0
        ix = ix+1
      end
      if dot
        ix = ix-1
      end
      path = child_index(path,ix)
    end
    if (dot || mode != 1) && lookup_node(doc,path) < 0
      doc = cat(doc,node(9,path,hex""))
    end
    if !dot
      return cat(cat(le(p,2),le(len(path),2)),cat(path,doc))
    end
    p = tskip(a,p+1,false)
  end
  return hex""
end

fn decimal_integer(s: Bytes) -> Bytes effect[Pure]
  let mut i = 0
  let mut radix = 10
  if s[0] == 43 || s[0] == 45
    i = 1
  end
  if len(s) > 2 && s[0] == 48
    i = 2
    radix = 16
    if s[1] == 98
      radix = 2
    end
    if s[1] == 111
      radix = 8
    end
  end
  let mut value = 0
  while i < len(s)
    if s[i] != 95
      value = value*radix-digit_value(s[i])
    end
    i = i+1
  end
  if s[0] != 45
    value = 0-value
  end
  if value < -9223372036854775807
    return b"-9223372036854775808"
  end
  return utf8_bytes(format_int(value))
end

# Exact normalized decimal significand and exponent, preserving signed zero.
fn decimal_float(s: Bytes) -> Bytes effect[Pure]
  let mut i = 0
  let mut sign = hex""
  if s[0] == 45 || s[0] == 43
    i = 1
    if s[0] == 45
      sign = hex"2d"
    end
  end
  if s[i] == 110
    return b"nan"
  end
  if s[i] == 105
    return cat(sign,b"inf")
  end
  let mut digits = hex""
  let mut exp = 0
  let mut point = false
  while i < len(s) && s[i] != 101 && s[i] != 69
    if s[i] == 46
      point = true
    else if s[i] != 95
      if len(digits) > 0 || s[i] != 48
        digits = cat(digits,oct(s[i]))
      end
      if point
        exp = exp-1
      end
    end
    i = i+1
  end
  if len(digits) == 0
    return cat(sign,b"0e0")
  end
  if i < len(s)
    i = i+1
    let neg = s[i] == 45
    if neg || s[i] == 43
      i = i+1
    end
    let mut add = 0
    while i < len(s)
      if s[i] != 95
        if add > 10000000
          return s
        end
        add = add*10+s[i]-48
      end
      i = i+1
    end
    if neg
      exp = exp-add
    else
      exp = exp+add
    end
  end
  while digits[len(digits)-1] == 48
    exp = exp+1
    digits = take(digits,0,len(digits)-1)
  end
  return cat(sign,cat(digits,cat(b"e",utf8_bytes(format_int(exp)))))
end
fn normalized_time(s: Bytes) -> Bytes effect[Pure]
  let mut r = hex""
  let mut i = 0
  while i < len(s)
    let x = s[i]
    if x == 116 || x == 32
      r = cat(r,b"T")
    else if x == 122
      r = cat(r,b"Z")
    else if x == 46
      let start = i
      i = i+1
      while i < len(s) && s[i] >= 48 && s[i] <= 57
        i = i+1
      end
      let mut last = i-1
      while last > start && s[last] == 48
        last = last-1
      end
      if last > start
        r = cat(r,take(s,start,last-start+1))
      end
      i = i-1
    else
      r = cat(r,oct(x))
    end
    i = i+1
  end
  return r
end
fn primitive(a: Bytes,path: Bytes) -> Bytes effect[Pure]
  if a[0] == 34 || a[0] == 39
    let str = tstring(a,0,false)
    return node(1,path,take(str,2,len(str)-2))
  end
  if a[0] == 116 || a[0] == 102
    return node(2,path,a)
  end
  if calendar(a)
    let mut kind = 8
    if a[2] != 58
      kind = 6
      if len(a) > 10
        kind = 7
        if a[len(a)-1] == 90 || a[len(a)-1] == 122 || a[len(a)-6] == 43 || a[len(a)-6] == 45
          kind = 5
        end
      end
    end
    return node(kind,path,normalized_time(a))
  end
  if num_kind(a) == 3
    return node(3,path,decimal_integer(a))
  end
  return node(4,path,decimal_float(a))
end
fn expand_value(a: Bytes,path: Bytes) -> Bytes effect[Pure]
  if a[0] != 91 && a[0] != 123
    return primitive(a,path)
  end
  let array = a[0] == 91
  let mut kind = 9
  if array
    kind = 10
  end
  let mut doc = node(kind,path,hex"")
  let mut p = tskip(a,1,array)
  let mut count = 0
  while p < len(a)-1
    let mut child = child_index(path,count)
    if !array
      let joined = join_path(a,p,path,doc,1)
      let n = rd(joined,2,2)
      child = take(joined,4,n)
      doc = take(joined,4+n,len(joined)-4-n)
      p = tskip(a,rd(joined,0,2)+1,false)
    end
    let stop = tvalue(a,p,0)
    doc = cat(doc,expand_value(take(a,p,stop-p),child))
    p = tskip(a,stop,array)
    if tc(a,p) == 44
      p = tskip(a,p+1,array)
    end
    count = count+1
  end
  return doc
end
fn toml_tree(a: Bytes) -> Bytes effect[Pure]
  let syntax = toml_document(a)
  if len(syntax) == 0
    return hex""
  end
  let mut doc = node(9,hex"",hex"")
  let mut base = hex""
  let mut i = 4
  while syntax[i] != 0
    let mode = syntax[i]
    let key = i+9+rd(syntax,i+1,2)
    let val = key+rd(syntax,i+3,2)+rd(syntax,i+5,2)
    let size = rd(syntax,i+7,2)
    let mut scope = base
    if mode != 1
      scope = hex""
    end
    let joined = join_path(syntax,key,scope,doc,mode)
    let n = rd(joined,2,2)
    let path = take(joined,4,n)
    doc = take(joined,4+n,len(joined)-4-n)
    if mode == 1
      doc = cat(doc,expand_value(take(syntax,val,size),path))
    else
      base = path
    end
    i = val+size
  end
  return doc
end

fn toml_quote(a: Bytes) -> Bytes effect[Pure]
  let mut out = hex"22"
  let mut i = 0
  let mut start = 0
  let digits = b"0123456789ABCDEF"
  while i < len(a)
    let c = a[i]
    if c == 34 || c == 92 || c < 32 || c == 127
      out = cat(out,take(a,start,i-start))
      if c == 34 || c == 92
        out = cat(out,cat(hex"5c",oct(c)))
      else
        out = cat(out,cat(hex"5c753030",cat(oct(digits[c/16]),oct(digits[c%16]))))
      end
      start = i+1
    end
    i = i+1
  end
  return cat(out,cat(take(a,start,i-start),hex"22"))
end

fn write_branch(tree: Bytes,j: Int,depth: Int) -> Bytes effect[Pure]
  if depth > 48
    return hex""
  end
  let kind = tree[j]
  let prefix = npath(tree,j)
  let n = len(prefix)
  if kind < 9
    let val = take(tree,j+5+n,rd(tree,j+3,2))
    if kind == 1
      return toml_quote(val)
    end
    return val
  end
  let mut i = j+nlen(tree,j)
  let mut out = hex""
  let mut k = 0
  while i < len(tree)
    let m = rd(tree,i+1,2)
    if m >= n+2 && view_equal(view_slice(tree,i+5,n),prefix)
      let off = i+5+n
      let length = rd(tree,off,2)
      if (kind == 9 && m == n+2+length) || (kind == 10 && m == n+4 && length == 65535)
        if k != 0
          if depth == 0
            out = cat(out,hex"0a")
          else
            out = cat(out,hex"2c20")
          end
        end
        if kind == 9
          out = cat(out,cat(toml_quote(take(tree,off+2,length)),hex"203d20"))
        end
        out = cat(out,write_branch(tree,i,depth+1))
        k = k+1
      end
    end
    i = i+nlen(tree,i)
  end
  if depth == 0
    return cat(out,hex"0a")
  end
  if kind == 10
    return cat(hex"5b",cat(out,hex"5d"))
  end
  return cat(hex"7b",cat(out,hex"7d"))
end
fn tree_same(a: Bytes,b: Bytes) -> Bool effect[Pure]
  if len(a) != len(b)
    return false
  end
  let mut i = 0
  while i < len(a)
    let k = lookup_node(b,npath(a,i))
    if k < 0 || !view_equal(take(a,i,nlen(a,i)),take(b,k,nlen(b,k)))
      return false
    end
    i = i+nlen(a,i)
  end
  return true
end
fn toml_encode(tree: Bytes) -> Bytes effect[Pure]
  if len(tree) < 5 || rb(tree,0,5) != rb(hex"0900000000",0,5)
    return hex""
  end
  let mut i = 0
  while i < len(tree)
    if i+5 > len(tree) || tree[i] < 1 || tree[i] > 10 || i+nlen(tree,i) > len(tree)
      return hex""
    end
    i = i+nlen(tree,i)
  end
  let out = write_branch(tree,0,0)
  if !tree_same(tree,toml_tree(out))
    return hex""
  end
  return out
end
