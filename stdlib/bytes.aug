module std_bytes
fn byte_at(data: Bytes, i: Int) -> Int effect[Pure]
  return data[i]
end
fn byte_sum(data: Bytes) -> Int effect[Pure]
  let mut i = 0
  let mut n = 0
  while i < len(data)
    n = n + data[i]
    i = i + 1
  end
  return n
end
