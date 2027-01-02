module std_http

# One message per connection. Header values are ASCII. Bodies use Bytes.
fn h_find(s: Str, start: Int, x: Int) -> Int effect[Pure]
  let mut i = start
  while i >= 0 && i < str_len(s)
    if str_byte(s, i) == x
      return i
    end
    i = i + 1
  end
  return -1
end

fn h_fold(x: Int) -> Int effect[Pure]
  if x >= 65 && x <= 90
    return x + 32
  end
  return x
end

fn h_equal(a: Str, b: Str) -> Bool effect[Pure]
  if str_len(a) != str_len(b)
    return false
  end
  let mut i = 0
  while i < str_len(a)
    if h_fold(str_byte(a, i)) != h_fold(str_byte(b, i))
      return false
    end
    i = i + 1
  end
  return true
end

fn h_token(s: Str) -> Bool effect[Pure]
  let mut i = 0
  while i < str_len(s)
    let x = h_fold(str_byte(s, i))
    if !(x >= 97 && x <= 122) && !(x >= 48 && x <= 57) && h_find("!#$%&'*+-.^_|~", 0, x) < 0 && x != 96
      return false
    end
    i = i + 1
  end
  return i > 0
end

fn h_clean(s: Str, minimum: Int) -> Bool effect[Pure]
  let mut i = 0
  while i < str_len(s)
    let x = str_byte(s, i)
    if x < minimum || x > 126
      return false
    end
    i = i + 1
  end
  return true
end

fn h_number(s: Str, base: Int) -> Int effect[Pure]
  let mut n = 0
  let mut i = 0
  if str_len(s) == 0
    return -1
  end
  while i < str_len(s)
    let d = h_find("0123456789abcdef", 0, h_fold(str_byte(s, i)))
    if d < 0 || d >= base
      return -1
    end
    n = n * base + d
    if n > 65536
      return -1
    end
    i = i + 1
  end
  return n
end

fn h_end(s: Str, i: Int) -> Int effect[Pure]
  let j = h_find(s, i, 13)
  if j < 0 || j + 1 >= str_len(s) || str_byte(s, j + 1) != 10
    return -1
  end
  return j
end

fn http_method(s: Str) -> Str effect[Pure]
  let i = h_find(s, 0, 32)
  if i <= 0
    return ""
  end
  return str_slice(s, 0, i)
end

fn http_target(s: Str) -> Str effect[Pure]
  let i = h_find(s, 0, 32) + 1
  let j = h_find(s, i, 32)
  if i < 1 || j <= i
    return ""
  end
  return str_slice(s, i, j)
end

fn http_path(s: Str) -> Str effect[Pure]
  let target = http_target(s)
  let q = h_find(target, 0, 63)
  if q < 0
    return target
  end
  return str_slice(target, 0, q)
end

fn http_query(s: Str) -> Str effect[Pure]
  let target = http_target(s)
  let q = h_find(target, 0, 63)
  if q < 0
    return ""
  end
  return str_slice(target, q + 1, str_len(target))
end

fn h_trim(s: Str) -> Str effect[Pure]
  let mut i = 0
  let mut j = str_len(s)
  while i < j && str_byte(s, i) == 32
    i = i + 1
  end
  while j > i && str_byte(s, j - 1) == 32
    j = j - 1
  end
  return str_slice(s, i, j)
end

fn http_header(s: Str, name: Str) -> Str effect[Pure]
  let mut pos = h_end(s, 0) + 2
  while pos < str_len(s)
    let stop = h_end(s, pos)
    let colon = h_find(s, pos, 58)
    if stop <= pos || colon <= pos || colon >= stop
      return ""
    end
    if h_equal(str_slice(s, pos, colon), name)
      return h_trim(str_slice(s, colon + 1, stop))
    end
    pos = stop + 2
  end
  return ""
end

# Length, -2 for chunked, -1 for invalid or ambiguous framing.
fn http_frame(s: Str, request: Bool) -> Int effect[Pure]
  let endline = h_end(s, 0)
  if endline < 1 || str_len(s) > 8192
    return -1
  end
  let line = str_slice(s, 0, endline)
  if !h_clean(line, 32)
    return -1
  end
  if request
    let target = http_target(line)
    let method = http_method(line)
    if !h_token(method) || !str_starts_with(target, "/") || str_contains(target, "#")
      return -1
    end
    if !str_eq(line, str_concat(method, str_concat(" ", str_concat(target, " HTTP/1.1"))))
      return -1
    end
  else
    if !str_starts_with(line, "HTTP/1.1 ") || str_len(line) < 13 || str_byte(line, 12) != 32
      return -1
    end
    let status = h_number(str_slice(line, 9, 12), 10)
    if status < 100 || status > 599
      return -1
    end
  end
  let mut host = false
  let mut size = -3
  let mut pos = endline + 2
  let mut fields = 0
  while pos < str_len(s) && fields <= 64
    let stop = h_end(s, pos)
    if stop == pos
      if stop + 2 != str_len(s) || (request && !host)
        return -1
      end
      if size == -3
        if request
          return 0
        end
        return -1
      end
      return size
    end
    let colon = h_find(s, pos, 58)
    if stop < pos || colon <= pos || colon >= stop
      return -1
    end
    let key = str_slice(s, pos, colon)
    let value = h_trim(str_slice(s, colon + 1, stop))
    if !h_token(key) || !h_clean(value, 32)
      return -1
    end
    if h_equal(key, "Host")
      if host || str_len(value) == 0 || !h_clean(value, 33)
        return -1
      end
      host = true
    end
    if h_equal(key, "Content-Length")
      if size != -3
        return -1
      end
      size = h_number(value, 10)
      if size < 0
        return -1
      end
    end
    if h_equal(key, "Transfer-Encoding")
      if size != -3 || !h_equal(value, "chunked")
        return -1
      end
      size = -2
    end
    fields = fields + 1
    pos = stop + 2
  end
  return -1
end

fn http_send(fd: Int, text: Str) -> Bool effect[Io]
  return net_write_all(fd, utf8_bytes(text))
end

fn h_read_line(fd: Int, limit: Int, deadline: Int) -> Str effect[Io]
  let mut line = ""
  while str_len(line) < limit
    let remain = deadline - clock_monotonic_ns()
    if remain <= 0
      return ""
    end
    let b = net_read(fd, 1, remain / 1000000 + 1)
    if len(b) != 1 || b[0] == 0 || b[0] > 126
      return ""
    end
    line = str_concat(line, str_from_bytes(b))
    if b[0] == 10
      if h_end(line, 0) != str_len(line) - 2 || str_len(line) < 2
        return ""
      end
      return line
    end
  end
  return ""
end

fn http_head(fd: Int, request: Bool, ms: Int) -> Str effect[Io]
  if ms < 1 || ms > 60000
    return ""
  end
  let deadline = clock_monotonic_ns() + ms * 1000000
  let mut s = ""
  while str_len(s) < 8192
    let line = h_read_line(fd, 2048, deadline)
    if str_len(line) == 0
      return ""
    end
    s = str_concat(s, line)
    if str_eq(line, "\r\n")
      if http_frame(s, request) == -1
        return ""
      end
      return s
    end
  end
  return ""
end

fn http_exact(fd: Int, n: Int, ms: Int) -> Bytes effect[Io]
  let mut body = utf8_bytes("")
  if n < 0 || n > 65536 || ms < 1 || ms > 60000
    return body
  end
  let until = clock_monotonic_ns() + ms * 1000000
  let mut rounds = 0
  while len(body) < n
    let remain = until - clock_monotonic_ns()
    if remain <= 0 || rounds >= 128
      return utf8_bytes("")
    end
    let part = net_read(fd, n - len(body), remain / 1000000 + 1)
    if len(part) == 0
      return utf8_bytes("")
    end
    body = bytes_concat(body, part)
    rounds = rounds + 1
  end
  return body
end

fn http_chunk_size(fd: Int, ms: Int) -> Int effect[Io]
  if ms < 1 || ms > 60000
    return -1
  end
  let line = h_read_line(fd, 32, clock_monotonic_ns() + ms * 1000000)
  if str_len(line) < 3
    return -1
  end
  return h_number(str_slice(line, 0, str_len(line) - 2), 16)
end

# Consume trailing CRLF also for the terminating zero chunk.
fn http_chunk_data(fd: Int, n: Int, ms: Int) -> Bytes effect[Io]
  let b = http_exact(fd, n, ms)
  if len(b) != n || !str_eq(str_from_bytes(http_exact(fd, 2, ms)), "\r\n")
    if n == 0
      return utf8_bytes("!")
    end
    return utf8_bytes("")
  end
  return b
end

fn http_request(fd: Int, method: Str, target: Str, host: Str, fields: Str, body: Str) -> Bool effect[Io]
  if !h_token(method) || !h_clean(target, 33) || !h_clean(host, 33) || str_len(body) > 65536
    return false
  end
  if str_len(fields) > 0 && !str_ends_with_ci(fields, "\r\n")
    return false
  end
  let line = str_concat(method, str_concat(" ", str_concat(target, " HTTP/1.1\r\nHost: ")))
  let head = str_concat(line, str_concat(host, str_concat("\r\nConnection: close\r\n", fields)))
  let wire = str_concat(head, str_concat("Content-Length: ", str_concat(format_int(str_len(body)), "\r\n\r\n")))
  if http_frame(wire, true) != str_len(body)
    return false
  end
  return http_send(fd, str_concat(wire, body))
end

fn http_client(host: Str, port: Int, ms: Int, method: Str, path: Str, headers: Str, body: Str) -> Int effect[Io]
  if ms < 1 || ms > 60000
    return -1
  end
  let fd = net_tcp_connect(host, port, ms)
  if fd < 0
    return -1
  end
  if !http_request(fd, method, path, str_concat(host, str_concat(":", format_int(port))), headers, body)
    let _ = net_close(fd)
    return -1
  end
  return fd
end

fn h_hex(n: Int) -> Str effect[Pure]
  let d = n % 16
  let tail = str_slice("0123456789abcdef", d, d + 1)
  if n < 16
    return tail
  end
  return str_concat(h_hex(n / 16), tail)
end

fn sse_start(fd: Int) -> Bool effect[Io]
  return http_send(fd, "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\nCache-Control: no-cache\r\nTransfer-Encoding: chunked\r\nConnection: close\r\n\r\n")
end

fn sse_event(fd: Int, data: Str) -> Bool effect[Io]
  if str_contains(data, "\r") || str_contains(data, "\n") || str_len(data) > 65528
    return false
  end
  let item = str_concat("data: ", str_concat(data, "\n\n"))
  let prefix = str_concat(h_hex(str_len(item)), "\r\n")
  return http_send(fd, str_concat(prefix, str_concat(item, "\r\n")))
end

fn sse_end(fd: Int) -> Bool effect[Io]
  return http_send(fd, "0\r\n\r\n")
end

# Return a complete text body or the caller-selected error sentinel.
fn http_text(fd: Int, size: Int, ms: Int, failure: Str) -> Str effect[Io]
  if size >= 0
    let body = str_from_bytes(http_exact(fd, size, ms))
    if str_len(body) == size
      return body
    end
    return failure
  end
  if size != -2
    return failure
  end
  let mut total = utf8_bytes("")
  let mut chunks = 0
  while chunks < 128
    let n = http_chunk_size(fd, ms)
    if n < 0 || n + len(total) > 65536
      return failure
    end
    let b = http_chunk_data(fd, n, ms)
    if len(b) != n
      return failure
    end
    if n == 0
      let text = str_from_bytes(total)
      if str_len(text) != len(total)
        return failure
      end
      return text
    end
    total = bytes_concat(total, b)
    chunks = chunks + 1
  end
  return failure
end

fn unix_accept(listener: Int, ms: Int, uid: Int, pid: Int) -> Int effect[Io]
  if uid < 0 || pid <= 0 || ms <= 0 || ms > 60000
    return -1
  end
  let peer = net_tcp_accept(listener, ms)
  if peer < 0
    return -1
  end
  if net_peer_uid(peer) != uid || net_peer_pid(peer) != pid
    let _ = net_close(peer)
    return -1
  end
  return peer
end
