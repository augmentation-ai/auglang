module std_thread
# Note: thread_spawn_i64(fn_ref, arg) and par_for_i64(start, stop, threads, fn_ref)
# are compile-time data-race checked compiler intrinsics invoked directly by name.
fn join_i64(tid: Int) -> Int effect[Io]
  return thread_join_i64(tid)
end

# Bounded integer job queue. Workers receive its handle through the
# checked thread_spawn_i64 entry point. Close, join, then release.
schema WorkerPool
  queue: Int
end
schema IntMessage
  status: Int
  value: Int
end
fn pool_new(capacity: Int) -> WorkerPool effect[Io]
  return WorkerPool { queue: chan_new(capacity) }
end
fn pool_send(pool: WorkerPool, value: Int, wait_ms: Int) -> Bool effect[Io]
  return chan_send(pool.queue, value, wait_ms)
end
fn pool_next(pool: WorkerPool, wait_ms: Int) -> IntMessage effect[Io]
  let pair = chan_recv(pool.queue, wait_ms)
  return IntMessage { status: pair[0], value: pair[1] }
end
# Returns one result per worker in input order, then 1 for successful cleanup or 0.
fn pool_finish(pool: WorkerPool, workers: List[Int]) -> List[Int] effect[Io]
  let closed = chan_close(pool.queue)
  let mut results: List[Int] = []
  let mut i = 0
  while i < len(workers)
    results = list_push(results, thread_join_i64(workers[i]))
    i = i + 1
  end
  if chan_free(pool.queue) && closed
    return list_push(results, 1)
  end
  return list_push(results, 0)
end
