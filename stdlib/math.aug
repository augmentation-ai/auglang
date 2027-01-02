module std_math
fn math_abs(n: Int) -> Int effect[Pure]
  if n < 0
    return -n
  end
  return n
end
fn math_clamp(n: Int, low: Int, high: Int) -> Int effect[Pure]
  assert low <= high
  if n < low
    return low
  end
  if n > high
    return high
  end
  return n
end
