## Expected error: E_LINEAR_UNRELEASED
module neg_linear_branch_leak

fn bad_deploy(1 lock: LockToken, ok: Bool) -> Unit effect[Mutate]
  if ok
    let _ = release_lock(lock)
  end
  return unit
end
