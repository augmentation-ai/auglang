module std_map
# Log of integer key/value pairs. The most recent write wins.
fn map_put(pairs: List[Int], key: Int, value: Int) -> List[Int] effect[Pure]
  assert len(pairs) % 2 == 0
  return list_push(list_push(pairs, key), value)
end
fn map_get(pairs: List[Int], key: Int, fallback: Int) -> Int effect[Pure]
  assert len(pairs) % 2 == 0
  let mut i = len(pairs)
  while i > 0
    i = i - 2
    if pairs[i] == key
      return pairs[i + 1]
    end
  end
  return fallback
end
