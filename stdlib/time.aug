module std_time
fn time_seconds() -> Int effect[Io]
  return unix_seconds()
end
fn time_elapsed(start: Int) -> Int effect[Io]
  return time_seconds() - start
end
