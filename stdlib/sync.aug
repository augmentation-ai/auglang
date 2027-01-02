module std_sync
fn new_atomic(init: Int) -> Int effect[Io]
  return atomic_new(init)
end
fn load_atomic(handle: Int) -> Int effect[Io]
  return atomic_load(handle)
end
fn store_atomic(handle: Int, value: Int) -> Bool effect[Io]
  return atomic_store(handle, value)
end
fn add_atomic(handle: Int, delta: Int) -> Int effect[Io]
  return atomic_fetch_add(handle, delta)
end
fn cas_atomic(handle: Int, expected: Int, desired: Int) -> Bool effect[Io]
  return atomic_cas(handle, expected, desired)
end
fn free_atomic(handle: Int) -> Bool effect[Io]
  return atomic_free(handle)
end
fn new_chan(capacity: Int) -> Int effect[Io]
  return chan_new(capacity)
end
fn send_chan(handle: Int, value: Int, timeout_ms: Int) -> Bool effect[Io]
  return chan_send(handle, value, timeout_ms)
end
fn recv_chan(handle: Int, timeout_ms: Int) -> List[Int] effect[Io]
  return chan_recv(handle, timeout_ms)
end
fn close_chan(handle: Int) -> Bool effect[Io]
  return chan_close(handle)
end
fn free_chan(handle: Int) -> Bool effect[Io]
  return chan_free(handle)
end
