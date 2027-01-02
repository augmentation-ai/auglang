## Transactional deployment lock demonstrating linear LockToken discipline.
module tx_deploy_lock

fn deploy(1 lock: LockToken, cfg: Scoped[Prod] Bytes, force_rollback: Bool) -> Result[Unit, Str] effect[Mutate]
  # Every branch must explicitly release or hold the linear LockToken.
  if is_healthy(cfg) && !force_rollback
    let _ = release_lock(lock)
    return Ok(unit)
  else
    let _ = hold_on_rollback(lock)
    return Err("unhealthy")
  end
end

test "deploy_healthy" effect[Mutate]
  let lock = acquire_lock()
  let res = deploy(lock, prod_cfg(), false)
  assert is_ok(res), "healthy deploy should succeed"
end

test "deploy_unhealthy_rollback" effect[Mutate]
  let lock = acquire_lock()
  let res = deploy(lock, prod_cfg(), true)
  assert is_err(res), "rollback flag must hold lock and return Err"
end
