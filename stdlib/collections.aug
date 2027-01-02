module collections

# Persistent vectors. The element function captures the previous
# version; indexing walks at most size closures.
schema Vec[T]
  size: Int
  read: Fn(Int) -> T effect[Pure]
end

fn empty_vec[T](seed: T) -> Vec[T] effect[Pure]
  let read = fn(i: Int) -> T effect[Pure]
    return seed
  end
  return Vec[T] { size: 0, read: read }
end

fn pushed[T](v: Vec[T], value: T) -> Vec[T] effect[Pure]
  let before = v.read
  let size = v.size
  let read = fn(i: Int) -> T effect[Pure]
    if i == size
      return value
    end
    return before(i)
  end
  return Vec[T] { size: size + 1, read: read }
end

fn element[T](v: Vec[T], i: Int) -> Result[T, Str] effect[Pure]
  if i < 0 || i >= v.size
    return Err("index")
  end
  let read = v.read
  return Ok(read(i))
end

# Power-of-two bucket table with separate chaining. Equal keys must
# have equal hashes. The map retains its hash function.
schema HashMap[K,V]
  keys: Vec[K]
  values: Vec[V]
  heads: List[Int]
  next: List[Int]
  hash: Fn(K) -> Int effect[Pure]
end

fn empty_map[K,V](k: K, v: V, hash: Fn(K) -> Int effect[Pure]) -> HashMap[K,V] effect[Pure]
  let keys = empty_vec[K](k)
  let values = empty_vec[V](v)
  let heads: List[Int] = [-1,-1,-1,-1,-1,-1,-1,-1]
  let links: List[Int] = []
  return HashMap[K,V] { keys: keys, values: values, heads: heads, next: links, hash: hash }
end

fn inserted[K,V](m: HashMap[K,V], k: K, v: V) -> HashMap[K,V] effect[Pure]
  let hash = m.hash
  let slot = hash(k) & (len(m.heads) - 1)
  let links = list_push(m.next, m.heads[slot])
  let mut heads: List[Int] = []
  let mut i = 0
  while i < len(m.heads)
    if i == slot
      heads = list_push(heads, len(m.next))
    else
      heads = list_push(heads, m.heads[i])
    end
    i = i + 1
  end
  let keys = pushed[K](m.keys, k)
  let values = pushed[V](m.values, v)
  return HashMap[K,V] { keys: keys, values: values, heads: heads, next: links, hash: hash }
end

fn lookup[K: Eq,V](m: HashMap[K,V], k: K) -> Result[V, Str] effect[Pure]
  let hash = m.hash
  let mut i = m.heads[hash(k) & (len(m.heads) - 1)]
  while i >= 0
    let key = element[K](m.keys, i)?
    if key == k
      return element[V](m.values, i)
    end
    i = m.next[i]
  end
  return Err("missing")
end

fn identity_result[T,E](r: Result[T,E]) -> Result[T,E] effect[Pure]
  let value = r?
  return Ok(value)
end

fn exercise() -> Result[Int, Str] effect[Pure]
  let hash = fn(k: Int) -> Int effect[Pure]
    return k
  end
  let v = empty_vec[Int](0)
  let a = pushed[Int](v, 7)
  let b = pushed[Int](a, 42)
  assert is_err(element[Int](a, 1))
  assert is_err(element[Int](b, -1))
  let first = element[Int](b, 0)?
  assert first == 7
  let m = empty_map[Int,Bool](0, false, hash)
  let x = inserted[Int,Bool](m, -1, true)
  let y = inserted[Int,Bool](x, 7, false)
  let z = inserted[Int,Bool](y, -1, false)
  let previous = lookup[Int,Bool](y, -1)?
  let colliding = lookup[Int,Bool](y, 7)?
  let updated = lookup[Int,Bool](z, -1)?
  assert previous && !colliding && !updated
  assert is_err(identity_result[Bool,Str](lookup[Int,Bool](z,15)))
  let last = identity_result[Int,Str](element[Int](b,1))?
  assert last == 42
  return Ok(last)
end

fn main() -> Int effect[Pure]
  assert is_ok(exercise())
  return 42
end
