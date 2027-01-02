## Expected error: E_EFFECT_ESCALATION
module neg_effect_escalation

fn bad_readonly() -> LockToken effect[ReadOnly]
  return acquire_lock()
end
