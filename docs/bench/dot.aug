module bench_vdot
arena heap(4096)
fn main() -> i64
  let mut a: slice<i64> = heap.alloc(512)
  let mut b: slice<i64> = heap.alloc(512)
  let mut seed = 1937
  let mut i = 0
  while i < 512
    seed = (seed * 1664525 + 1013904223) & 2147483647
    a[i] = (seed / 131072) & 255
    seed = (seed * 1664525 + 1013904223) & 2147483647
    b[i] = (seed / 131072) & 255
    i = i + 1
  end
  let mut total = 0
  let mut rep = 0
  while rep < 200000
    let mut j = 0
    let mut acc = 0
    while j < 512
      acc = acc + a[j] * b[j]
      j = j + 1
    end
    total = total + (acc & 65535)
    seed = (seed * 1664525 + 1013904223) & 2147483647
    a[(seed / 65536) & 511] = (seed / 128) & 255
    rep = rep + 1
  end
  return total
end
