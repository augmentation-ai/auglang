module std_net
fn net_echo(text: Str) -> Str effect[Io]
  assert len(text) > 0 && len(text) <= 1200
  return udp_loopback(text)
end
fn net_probe() -> Bool effect[Io]
  return net_echo("ping") == "ping"
end
fn tcp_listen(bind_addr: Str, port: Int) -> Int effect[Io]
  return net_tcp_listen(bind_addr, port)
end
fn tcp_local_port(handle: Int) -> Int effect[Io]
  return net_tcp_local_port(handle)
end
fn tcp_accept(handle: Int, timeout_ms: Int) -> Int effect[Io]
  return net_tcp_accept(handle, timeout_ms)
end
fn tcp_connect(host: Str, port: Int, timeout_ms: Int) -> Int effect[Io]
  return net_tcp_connect(host, port, timeout_ms)
end
fn unix_connect(path: Str, timeout_ms: Int) -> Int effect[Io]
  return net_unix_connect(path, timeout_ms)
end
fn sock_read(handle: Int, max_bytes: Int, timeout_ms: Int) -> Bytes effect[Io]
  return net_read(handle, max_bytes, timeout_ms)
end
fn sock_write_all(handle: Int, data: Bytes) -> Bool effect[Io]
  return net_write_all(handle, data)
end
fn sock_close(handle: Int) -> Bool effect[Io]
  return net_close(handle)
end
