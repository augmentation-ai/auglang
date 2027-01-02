module route
fn main() -> Int effect[Pure]
  let mut i = 0
  let mut total = 0
  let mut seed = 1937
  while i < 20000000
    seed = (seed * 1664525 + 1013904223) & 2147483647
    let path = seed / 8388608
    let method = (seed / 65536) & 3
    if method == 0 && path < 32
      total = total + 200
    else
      if method == 1 && path < 128
        total = total + 201
      else
        total = total + 404
      end
    end
    i = i + 1
  end
  return total
end
