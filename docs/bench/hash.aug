module hash
fn main() -> Int effect[Pure]
  let mut h = 17
  let mut seed = 1937
  let mut i = 0
  while i < 20000000
    seed = (seed * 1664525 + 1013904223) & 2147483647
    h = ((h ^ (seed / 8388608)) * 16777619) & 2147483647
    i = i + 1
  end
  return h
end
