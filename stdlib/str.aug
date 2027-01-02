module std_str
fn str_size(s: Str) -> Int effect[Pure]
  return len(s)
end
fn str_empty(s: Str) -> Bool effect[Pure]
  return len(s) == 0
end
fn str_join(a: Str, sep: Str, b: Str) -> Str effect[Pure]
  return str_concat(str_concat(a, sep), b)
end
