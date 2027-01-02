module std_service

# Unicode scalar indexes for valid UTF-8. Existing byte APIs are unchanged.
fn scalar_offset(text: Str, index: Int) -> Int effect[Pure]
  let mut offset = 0
  let mut count = 0
  while offset < str_len(text)
    let b = str_byte(text, offset)
    if b < 128 || b >= 192
      if count == index
        return offset
      end
      count = count + 1
    end
    offset = offset + 1
  end
  if count == index
    return offset
  end
  return -1
end

fn scalar_slice(text: Str, first: Int, stop: Int) -> Str effect[Pure]
  let lo = scalar_offset(text, first)
  let hi = scalar_offset(text, stop)
  if lo < 0 || hi < lo
    return ""
  end
  return str_slice(text, lo, hi)
end

fn json_string_pair(key: Str, value: Str) -> Str effect[Pure]
  let field = str_concat(json_quote(key), str_concat(":", json_quote(value)))
  return str_concat("{", str_concat(field, "}"))
end

fn service_result(code: Int, detail: Str) -> Str effect[Pure]
  let head = str_concat("{\"code\":", format_int(code))
  let tail = str_concat(",\"detail\":", json_quote(detail))
  return str_concat(head, str_concat(tail, "}"))
end

fn save_result(path: Str, text: Str) -> Str effect[Io]
  let data = utf8_bytes(text)
  if !fs_write_atomic(path, data)
    return service_result(1, "atomic write failed")
  end
  return service_result(0, sha256_bytes(data))
end

fn http_json_reply(body: Str) -> Str effect[Pure]
  let head = "HTTP/1.1 200 OK\r\nConnection: close\r\nContent-Type: application/json\r\nContent-Length: "
  let size = format_int(str_len(body))
  return str_concat(str_concat(head, size), str_concat("\r\n\r\n", body))
end

# Fixed health request prevents untrusted input from entering HTTP headers.
fn health_request() -> Str effect[Pure]
  return "GET /health HTTP/1.0\r\nConnection: close\r\n\r\n"
end

fn read_head(handle: Int) -> Str effect[Io]
  let mut data = ""
  let mut rounds = 0
  while rounds < 16
    let chunk = net_read(handle, 4096, 250)
    if len(chunk) == 0
      return ""
    end
    data = str_concat(data, str_from_bytes(chunk))
    if str_len(data) > 8192
      return ""
    end
    let text = data
    if str_contains(text, "\r\n\r\n")
      return text
    end
    rounds = rounds + 1
  end
  return ""
end

fn health_once(listener: Int, body: Str) -> Bool effect[Io]
  let peer = net_tcp_accept(listener, 1000)
  if peer < 0
    return false
  end
  let req = read_head(peer)
  let mut ok = false
  if str_starts_with(req, "GET /health HTTP/1.0\r\n") || str_starts_with(req, "GET /health HTTP/1.1\r\n")
    ok = net_write_all(peer, utf8_bytes(http_json_reply(body)))
  end
  let _ = net_close(peer)
  return ok
end

fn health_exchange(peer: Int) -> Str effect[Io]
  if peer < 0
    return service_result(1, "connect failed")
  end
  let mut code = 2
  if net_write_all(peer, utf8_bytes(health_request()))
    let reply = read_head(peer)
    if str_starts_with(reply, "HTTP/1.1 200 ") || str_starts_with(reply, "HTTP/1.0 200 ")
      code = 0
    end
  end
  let _ = net_close(peer)
  if code == 0
    return service_result(0, "healthy")
  end
  return service_result(2, "missing or non-200 response")
end

fn tcp_health(host: Str, port: Int) -> Str effect[Io]
  return health_exchange(net_tcp_connect(host, port, 1000))
end

fn unix_health(path: Str) -> Str effect[Io]
  return health_exchange(net_unix_connect(path, 1000))
end

# One connection per process. Accept=yes, standard input and output on the socket.
fn activated_health(body: Str) -> Int effect[Io]
  let first = read_line()
  if !str_eq(first, "GET /health HTTP/1.0\r") && !str_eq(first, "GET /health HTTP/1.1\r")
    return 64
  end
  let mut remaining = 8192
  let mut lines = 0
  while lines < 64
    let field = read_line()
    remaining = remaining - str_len(field) - 1
    if remaining < 0 || str_len(field) == 0
      return 65
    end
    if str_eq(field, "\r")
      print_raw(http_json_reply(body))
      return 0
    end
    lines = lines + 1
  end
  return 65
end
