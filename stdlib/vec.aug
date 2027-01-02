module std_vec
fn vec_push(xs: List[Int], x: Int) -> List[Int] effect[Pure]
  return list_push(xs, x)
end
fn vec_sum(xs: List[Int]) -> Int effect[Pure]
  let mut i = 0
  let mut total = 0
  while i < len(xs)
    total = total + xs[i]
    i = i + 1
  end
  return total
end
fn vec_contains(xs: List[Int], x: Int) -> Bool effect[Pure]
  let mut i = 0
  while i < len(xs)
    if xs[i] == x
      return true
    end
    i = i + 1
  end
  return false
end
