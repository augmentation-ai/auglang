module checked_rules

fn doubled(value: Int) -> Int effect[Pure]
  return value * 2 + (3 - 3)
end

@prove
fn read_slot(xs: List[Int], i: Range[0, 7, Int]) -> Int effect[Pure]
  if i < len(xs)
    return xs[i]
  else
    return 0
  end
end

@prove
fn score(n: Range[-8, 8, Int], d: Range[1, 4, Int]) -> Int effect[Pure]
  return (n * n + 4) / d
end

@prove
fn count() -> Int effect[Pure]
  let mut i = 0
  while i < 12
    i = i + 1
  end
  return i
end
