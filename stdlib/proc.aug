module std_proc
fn run_argv(exe: Str, args_nl: Str, cwd: Str, timeout_ms: Int) -> Str effect[Io]
  return proc_run_argv(exe, args_nl, cwd, timeout_ms)
end
