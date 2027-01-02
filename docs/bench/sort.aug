module sort
arena heap(4096)
fn main() -> i64
  let mut a: slice<i64> = heap.alloc(64)
  let mut seed = 1937
  let mut rep = 0
  let mut total = 0
  while rep < 5000
    let mut i = 0
    while i < 64
      seed = (seed * 1664525 + 1013904223) & 2147483647
      a[i] = (seed / 131072) & 255
      i = i + 1
    end
    i = 63
    while i > 0
      let mut j = 0
      while j < i
        let x = a[j]
        let y = a[j + 1]
        if x > y
          a[j] = y
          a[j + 1] = x
        end
        j = j + 1
      end
      i = i - 1
    end
    i = 0
    while i < 64
      total = total + i * a[i]
      i = i + 1
    end
    rep = rep + 1
  end
  return total
end
