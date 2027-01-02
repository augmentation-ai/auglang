module std_os
fn os_env(name: Str) -> Str effect[Io]
  return env_get(name)
end
fn os_argc() -> Int effect[Io]
  return cli_argc()
end
fn os_arg(idx: Int) -> Str effect[Io]
  return cli_arg(idx)
end
fn os_monotonic_ns() -> Int effect[Io]
  return clock_monotonic_ns()
end
fn os_exit(code: Int) -> Int effect[Io]
  return exit_code(code)
end
