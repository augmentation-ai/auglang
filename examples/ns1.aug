module example
import std.vec
import std.math

schema Bounds[T]
  lower: T
  upper: T
end

fn maximum[T: Ord](left: T, right: T) -> T effect[Pure]
  if left > right
    return left
  end
  return right
end

fn main() -> Int effect[Pure]
  let limits = Bounds[Int] { lower: 0, upper: 42 }
  let offset = vec_sum([10, 20, 7])
  let step = fn(n: Int) -> Int effect[Pure]
    return math_clamp(offset + n, limits.lower, limits.upper)
  end
  return maximum[Int](step(6), step(1))
end
