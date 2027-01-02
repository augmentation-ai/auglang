module ternary
extern fn open_read(s: Str,flags: Int) -> Int effect[Io] safety[Safe] c_symbol "__open_2"
extern fn filesize(fd: Int,off: Int,whence: Int) -> Int effect[Io] safety[Safe] c_symbol "__lseek"
extern fn close_fd(fd: Int) -> Int effect[Io] safety[Safe] c_symbol "__close"
extern fn alloc(a: Int,n: Int,p: Int,f: Int,d: Int,o: Int) -> Int effect[Io] safety[Safe] c_symbol "mmap"
extern fn release(a: Int,n: Int) -> Int effect[Io] safety[Safe] c_symbol "munmap"
extern fn get(a: Int,o: Int) -> Int effect[Io] safety[Safe] c_symbol "__atomic_load_8"
extern fn put(a: Int,v: Int,o: Int) -> Int effect[Io] safety[Safe] c_symbol "__atomic_exchange_8"
extern fn pop(a: Int) -> Int effect[Io] safety[Safe] c_symbol "__builtin_popcountll"
extern fn byteget(a: Int,o: Int) -> Int effect[Io] safety[Safe] c_symbol "__atomic_load_1"
extern fn byteput(a: Int,v: Int,o: Int) -> Int effect[Io] safety[Safe] c_symbol "__atomic_exchange_1"
extern fn wordget(a: Int,o: Int) -> Int effect[Io] safety[Safe] c_symbol "__atomic_load_4"
extern fn wordput(a: Int,v: Int,o: Int) -> Int effect[Io] safety[Safe] c_symbol "__atomic_exchange_4"
extern fn fma32(a: Float,b: Float,c: Float) -> Float effect[Io] safety[Safe] c_symbol "__builtin_fmaf"

fn mem(n: Int) -> Int effect[Io]
  assert n > 0 && n <= 128000000
  let a = alloc(0,n,3,34,-1,0)
  assert a > 0 && a % 64 == 0
  return a
end

fn lognum(tag: Str,x: Int) -> Int effect[Io]
  print_line(str_concat(tag,format_int(x)))
  return 0
end

fn init(rank: Int,k: Int) -> Int effect[Io]
  let mut i = 0
  while i < k
    let _ = put(rank+i*8,9000000000000,0)
    i = i+1
  end
  return 0
end

fn offer(rank: Int,k: Int,score: Int,id: Int) -> Int effect[Io]
  let v = score*100001+id
  let mut i = k-1
  if get(rank+8*i,0) <= v
    return 0
  end
  while i > 0
    let x = get(rank+8*i-8,0)
    if x <= v
      let _ = put(rank+8*i,v,0)
      return 0
    end
    let _ = put(rank+8*i,x,0)
    i = i-1
  end
  let _ = put(rank+8*i,v,0)
  return 0
end

fn scan(bank: Int,q: Int,n: Int,rank: Int,k: Int) -> Int effect[Io]
  assert n >= k && k > 0 && n <= 100000 && k <= 50
  let _ = init(rank,k)
  let mut i = 0
  while i < n
    let base = bank+i*1280
    let mut j = 0
    let mut d = 0
    while j < 1280
      d = d+pop(get(base+j,0) ^ get(q+j,0))
      j = j+8
    end
    let _ = offer(rank,k,d,i)
    i = i+1
  end
  return 0
end

fn hits(a: Int,b: Int,k: Int) -> Int effect[Io]
  let mut i = 0
  let mut count = 0
  while i < k
    let mut j = 0
    while j < k
      if get(a+8*i,0)%100001 == get(b+8*j,0)%100001
        count = count+1
        j = k
      end
      j = j+1
    end
    i = i+1
  end
  return count
end

fn nextval(seed: Int) -> Int effect[Pure]
  return seed*48271%2147483647
end

fn indexbench(n: Int,scratch: Int) -> Int effect[Io]
  let bank = mem(n*1280)
  let q = scratch
  let dense = q+1280
  let rank = dense+400
  let masks = [0,1,3,7,15,31,63,127,255]
  let mut seed = 17391
  let mut i = 0
  while i < n
    let mut j = 0
    while j < 1280
      seed = nextval(seed)
      let _ = byteput(bank+1280*i+j,masks[seed%9],0)
      j = j+1
    end
    i = i+1
  end
  let mut trial = 0
  while trial < 3
    let mut t = 0
    while t < 1280
      seed = nextval(seed)
      let _ = byteput(q+t,masks[seed%9],0)
      let _ = byteput(q+4096+t,seed%9,0)
      t = t+1
    end
    let l1 = scratch+2504
    let _ = init(l1,50)
    let _ = init(dense,50)
    let mut state = 17391
    i = 0
    while i < n
      let mut manhattan = 0
      let mut dist = 0.0
      let mut j = 0
      while j < 1280
        state = nextval(state)
        let diff = int_to_float(state%9)-int_to_float(byteget(q+4096+j,0))
        if diff < 0.0
          manhattan = manhattan-float_to_int(diff)
        else
          manhattan = manhattan+float_to_int(diff)
        end
        dist = dist+diff*diff
        j = j+1
      end
      let _ = offer(l1,50,manhattan,i)
      let _ = offer(dense,50,float_to_int(dist),i)
      i = i+1
    end
    let start = clock_monotonic_ns()
    let _ = scan(bank,q,n,rank,50)
    let _ = lognum("scan_us=",(clock_monotonic_ns()-start)/1000)
    let mut z = 0
    while z < 50
      assert get(rank+8*z,0) == get(l1+8*z,0)
      z = z+1
    end
    print_line("dense_L1_top50_order_and_scores_exact")
    if n == 128
      let keys = [360903726,359903721,356703584]
      let h10 = [7,6,8]
      let h50 = [44,45,43]
      assert get(rank,0) == keys[trial]
      assert hits(rank,dense,10) == h10[trial] && hits(rank,dense,50) == h50[trial]
    end
    let _ = lognum("hits10=",hits(rank,dense,10))
    let _ = lognum("hits50=",hits(rank,dense,50))
    let _ = lognum("best_key=",get(rank,0))
    trial = trial+1
  end
  let _ = scan(bank,q,128,scratch+6000,4)
  let _ = scan(bank,q,96,scratch+6100,4)
  if n == 128
    let blocks = [17,89,85,86]
    let mut b = 0
    while b < 4
      assert get(scratch+6000+8*b,0)%100001 == blocks[b]
      b = b+1
    end
  end
  let _ = release(bank,n*1280)
  return 0
end
fn signed(x: Int) -> Int effect[Pure]
  if x >= 128
    return x-256
  end
  return x
end

fn single(x: Int) -> Int effect[Pure]
  if x == 0
    return 0
  end
  let u = (f64_to_bits(int_to_float(x)) & 9223372036854775807)/536870912-7516192768
  if x < 0
    return u+2147483648
  end
  return u
end

fn widen(word: Int) -> Float effect[Pure]
  let a = word & 2147483647
  if a == 0
    return 0.0
  end
  let v = bits_to_f64((a+7516192768)*536870912)
  if (word & 2147483648) != 0
    return 0.0-v
  end
  return v
end

fn tables(x: Int,lut: Int,cols: Int) -> Int effect[Io]
  let mut j = 0
  while j < cols
    let mut m = 0
    while m < 16
      let mut sum = 128
      let mut lane = 0
      let mut bits = m
      while lane < 4
        if bits%2 == 1
          sum = sum+signed(byteget(x+j+lane,0))
        end
        bits = bits/2
        lane = lane+1
      end
      assert sum >= 0 && sum <= 255
      let _ = byteput(lut+4*j+m,sum,0)
      m = m+1
    end
    j = j+4
  end
  return 0
end

fn dot(p: Int,lut: Int,groups: Int) -> Int effect[Io]
  let mut a = 0
  let mut j = 0
  let mut t = lut
  while j < groups
    let z = byteget(p+j,0)
    a = a+byteget(t+(z & 15),0)-byteget(t+z/16,0)
    t = t+16
    j = j+1
  end
  return a
end

fn pack4(code: Int) -> Int effect[Pure]
  let mut v = code
  let mut bit = 1
  let mut z = 0
  while bit <= 8
    if v%3 == 1
      z = z | bit
    end
    if v%3 == 2
      z = z | (bit*16)
    end
    v = v/3
    bit = bit+bit
  end
  return z
end

fn convert(src: Int,dst: Int) -> Int effect[Io]
  let mut i = 0
  let mut v = 0
  let mut scale = 1
  let mut group = 0
  while i < 4
    let mut r = byteget(src+i,0)
    if r >= 243
      return 65
    end
    let mut j = 0
    while j < 5
      v = v+(r%3)*scale
      r = r/3
      scale = scale*3
      if scale == 81
        let _ = byteput(dst+group,pack4(v),0)
        group = group+1
        scale = 1
        v = 0
      end
      j = j+1
    end
    i = i+1
  end
  return 0
end

fn legacytest(p: Int) -> Int effect[Io]
  let mut i = 0
  while i < 243
    let _ = byteput(p,i,0)
    let _ = byteput(p+1,242-i,0)
    let _ = byteput(p+2,121,0)
    let _ = byteput(p+3,242,0)
    assert convert(p,p+4) == 0
    let divs = [1,3,9,27,81]
    let bits = [1,2,4,8]
    let mut lane = 0
    while lane < 20
      let t = (byteget(p+lane/5,0)/divs[lane%5])%3
      let z = byteget(p+4+lane/4,0)
      let mask = bits[lane%4]
      assert ((z & mask) != 0) == (t == 1)
      assert ((z & (16*mask)) != 0) == (t == 2)
      lane = lane+1
    end
    i = i+1
  end
  let _ = byteput(p,243,0)
  assert convert(p,p+4) == 65
  return 0
end

fn gem(rows: Int,cols: Int,rank: Int) -> Int effect[Io]
  assert rows >= 64 && rows <= 2048 && cols >= 4 && cols <= 6144 && cols%4 == 0
  let n = rows*cols
  let size = n*6+cols*9+rows*24
  let w = mem(size)
  let f = w+n
  let p = f+4*n
  let x = w+6*n
  let xf = x+cols
  let lut = xf+4*cols
  let out = lut+4*cols
  let ref = out+8*rows
  let fp = ref+8*rows
  let mut seed = 173
  let mut j = 0
  while j < cols
    seed = nextval(seed)
    let v = seed%63-31
    let _ = byteput(x+j,v,0)
    let _ = wordput(xf+4*j,single(v),0)
    j = j+1
  end
  j = 0
  while j < n
    seed = nextval(seed)
    let code = seed%81
    let _ = byteput(p+j/4,pack4(code),0)
    let mut r = code
    let mut lane = 0
    while lane < 4
      let mut v = r%3
      if v == 2
        v = -1
      end
      let _ = byteput(w+j+lane,v,0)
      let _ = wordput(f+4*(j+lane),single(v),0)
      r = r/3
      lane = lane+1
    end
    j = j+4
  end
  let _ = lognum("rows=",rows)
  let _ = lognum("cols=",cols)
  let mut trial = 0
  while trial < 3
    let mut start = clock_monotonic_ns()
    let _ = tables(x,lut,cols)
    let mut i = 0
    while i < rows
      let _ = put(out+8*i,dot(p+i*(cols/4),lut,cols/4),0)
      i = i+1
    end
    let _ = lognum("lut_us=",(clock_monotonic_ns()-start)/1000)
    i = 0
    start = clock_monotonic_ns()
    while i < rows
      let mut acc = 0
      j = 0
      while j < cols
        acc = acc+signed(byteget(w+i*cols+j,0))*signed(byteget(x+j,0))
        j = j+1
      end
      let _ = put(ref+8*i,acc,0)
      i = i+1
    end
    let _ = lognum("i8_us=",(clock_monotonic_ns()-start)/1000)
    i = 0
    start = clock_monotonic_ns()
    while i < rows
      let mut acc = 0.0
      j = 0
      while j < cols
        acc = fma32(widen(wordget(f+4*(i*cols+j),0)),widen(wordget(xf+4*j,0)),acc)
        j = j+1
      end
      let _ = put(fp+8*i,f64_to_bits(acc),0)
      i = i+1
    end
    let _ = lognum("f32_us=",(clock_monotonic_ns()-start)/1000)
    i = 0
    while i < rows
      let expected = get(ref+8*i,0)
      assert get(out+8*i,0) == expected
      assert bits_to_f64(get(fp+8*i,0)) == int_to_float(expected)
      i = i+1
    end
    trial = trial+1
  end
  let mut b = 0
  while b < 4
    let block = get(rank+8*b,0)%100001
    assert block*16+15 < rows
    let _ = lognum("selected_block=",block)
    j = 16*block
    while j < 16*block+16
      assert dot(p+j*(cols/4),lut,cols/4) == get(ref+8*j,0)
      j = j+1
    end
    b = b+1
  end
  let _ = release(w,size)
  print_line("dense_exact sparse_exact")
  return 0
end

fn checkfile(path: Str) -> Int effect[Io]
  let raw = fs_read_bytes(path)
  if !str_eq(sha256_bytes(raw),"603db63234c18de48f420eb036c4f86131d6bbdb7a7a26cd53b7987b0a209d9f")
    return exit_code(65)
  end
  let p = mem(128)
  let mut i = 0
  while i < 4
    let z = raw[i]
    if ((z & 15) & (z/16)) != 0
      return exit_code(65)
    end
    let _ = byteput(p+i,z,0)
    let _ = byteput(p+4+i,i*i,0)
    i = i+1
  end
  let _ = tables(p+4,p+16,4)
  assert dot(p,p+16,1) == -1
  assert dot(p+1,p+16,1) == -5
  assert dot(p+2,p+16,1) == 1
  assert dot(p+3,p+16,1) == 5
  let _ = release(p,128)
  return 0
end

fn runfile() -> Int effect[Io]
  let raw = fs_read_bytes(cli_arg(2))
  if !str_eq(sha256_bytes(raw),cli_arg(3)) || len(raw) < 5
    return exit_code(65)
  end
  let rows = raw[0]+256*raw[1]
  let cols = raw[2]+256*raw[3]
  if rows < 1 || rows > 2048 || cols < 4 || cols > 6144 || cols%4 != 0
    return exit_code(65)
  end
  let n = rows*(cols/4)
  if len(raw) != n+4
    return exit_code(65)
  end
  let act = fs_read_bytes(cli_arg(4))
  if len(act) != cols
    return exit_code(65)
  end
  let size = n+5*cols
  let p = mem(size)
  let x = p+n
  let lut = x+cols
  let mut i = 0
  while i < n
    let z = raw[i+4]
    if ((z & 15) & (z/16)) != 0
      return exit_code(65)
    end
    let _ = byteput(p+i,z,0)
    i = i+1
  end
  i = 0
  while i < cols
    let a = signed(act[i])
    if a < -31 || a > 31
      return exit_code(65)
    end
    let _ = byteput(x+i,a,0)
    i = i+1
  end
  let _ = tables(x,lut,cols)
  i = 0
  while i < rows
    print_line(format_int(dot(p+i*(cols/4),lut,cols/4)))
    i = i+1
  end
  let _ = release(p,size)
  return exit_code(0)
end

fn search() -> Int effect[Io]
  let fd = open_read(cli_arg(2),657408)
  if fd < 0
    return exit_code(65)
  end
  let size = filesize(fd,0,2)
  if size < 1280 || size > 128000000 || size%1280 != 0
    let _ = close_fd(fd)
    return exit_code(65)
  end
  let bank = alloc(0,size,1,2,fd,0)
  let _ = close_fd(fd)
  if bank <= 0 || bank%64 != 0
    return exit_code(65)
  end
  let query = fs_read_bytes(cli_arg(3))
  if len(query) != 1280
    return exit_code(65)
  end
  let q = mem(1680)
  let rank = q+1280
  let mut i = 0
  while i < 1280
    let _ = byteput(q+i,query[i],0)
    i = i+1
  end
  let n = size/1280
  let mut k = 50
  if n < k
    k = n
  end
  let _ = scan(bank,q,n,rank,k)
  i = 0
  while i < k
    let v = get(rank+8*i,0)
    print_line(str_concat(format_int(v%100001),str_concat(" ",format_int(v/100001))))
    i = i+1
  end
  let _ = release(q,1680)
  let _ = release(bank,size)
  return exit_code(0)
end

fn main() -> Int effect[Io]
  if !str_eq(env_get("AUG_READONLY_GATE"),"1")
    return exit_code(64)
  end
  if cli_argc() == 4 && str_eq(cli_arg(1),"search")
    return search()
  end
  if cli_argc() == 5 && str_eq(cli_arg(1),"gemv")
    return runfile()
  end
  if cli_argc() != 3
    return exit_code(64)
  end
  let _ = checkfile(cli_arg(2))
  let scratch = mem(8192)
  if str_eq(cli_arg(1),"bench")
    let _ = indexbench(100000,scratch)
    let _ = gem(2048,2048,scratch+6000)
    let _ = gem(1536,6144,scratch+6100)
  else
    assert str_eq(cli_arg(1),"test")
    assert pop(-1) == 64 && pop(5) == 2
    assert pack4(5) == 18 && pack4(80) == 240
    let _ = legacytest(scratch)
    let _ = indexbench(128,scratch)
    let _ = gem(2048,64,scratch+6000)
  end
  let _ = release(scratch,8192)
  return exit_code(0)
end
