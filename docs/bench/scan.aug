module scan
fn main() -> Int effect[Pure]
  let mut seed = 1937
  let mut n = 0
  let mut i = 0
  while i < 24000000
    seed = (seed * 1664525 + 1013904223) & 2147483647
    let x = seed / 8388608
    if (x & 192) != 128
      n = n + 1
    end
    if x == 34
      n = n + 7
    end
    if x == 58
      n = n + 7
    end
    i = i + 1
  end
  return n
end
