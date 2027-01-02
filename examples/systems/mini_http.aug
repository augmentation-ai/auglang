module mini_http
import std.http
import std.unicode

fn dispatch(peer: Int, wal: Str) -> Bool effect[Io]
  let head = http_head(peer, true, 1500)
  if str_eq(http_method(head), "GET") && str_eq(http_path(head), "/health")
    return http_send(peer, "HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok")
  end
  if !str_eq(http_method(head), "POST") || !str_eq(http_path(head), "/events") || !str_eq(http_query(head), "stream=1")
    return http_send(peer, "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
  end
  if !str_eq(http_header(head, "X-Test"), "local")
    return false
  end
  let body = http_text(peer, http_frame(head, true), 1000, "")
  let message = json_get_str(body, "text")
  if str_len(message) == 0
    return false
  end
  let record = str_concat("{\"text\":", str_concat(json_quote(message), "}"))
  let mut prior = ""
  if fs_exists(wal)
    prior = str_from_bytes(fs_read_bytes(wal))
    if str_len(prior) == 0 || str_len(prior) > 65536 || !str_ends_with_ci(prior, "\n")
      return false
    end
  end
  if !fs_write_atomic(wal, utf8_bytes(str_concat(prior, str_concat(record, "\n"))))
    return false
  end
  return sse_start(peer) && sse_event(peer, record) && sse_event(peer, json_quote(grapheme_slice(message, 0, 1))) && sse_end(peer)
end

fn client_request(fd: Int) -> Bool effect[Io]
  return http_request(fd, "POST", "/events?stream=1", "localhost", "x-test: local\r\n", "{\"text\":\"\\ud83d\\ude42\\u754c\"}")
end

fn client_stream(fd: Int) -> Bool effect[Io]
  let response = http_head(fd, false, 1500)
  assert str_eq(http_target(response), "200")
  assert str_eq(http_header(response, "content-type"), "text/event-stream")
  assert http_frame(response, false) == -2
  let n = http_chunk_size(fd, 1000)
  assert n > 0
  assert str_eq(str_from_bytes(http_chunk_data(fd, n, 1000)), str_concat("data: {\"text\":\"", str_concat(json_unquote("\"\\ud83d\\ude42\\u754c\""), "\"}\n\n")))
  let m = http_chunk_size(fd, 1000)
  assert m > 0
  assert str_eq(str_from_bytes(http_chunk_data(fd, m, 1000)), str_concat("data: \"", str_concat(json_unquote("\"\\ud83d\\ude42\""), "\"\n\n")))
  assert http_chunk_size(fd, 1000) == 0
  return len(http_chunk_data(fd, 0, 1000)) == 0
end

fn main() -> Int effect[Io]
  if cli_argc() < 3
    return exit_code(64)
  end
  let path = cli_arg(1)
  let wal = cli_arg(2)
  if cli_argc() == 5 && str_eq(cli_arg(3), "serve")
    let server = net_unix_listen(path)
    if server < 0
      return exit_code(65)
    end
    let sock = net_tcp_accept(server, 4000)
    let pid = net_peer_pid(sock)
    let valid = sock > 0 && unix_uid() >= 0 && net_peer_uid(sock) == unix_uid() && pid > 0 && str_eq(format_int(pid), cli_arg(4))
    let ok = valid && dispatch(sock, wal)
    let _ = net_close(sock)
    let clean = net_close(server)
    if !ok || !clean
      return exit_code(66)
    end
    return exit_code(0)
  end
  if cli_argc() == 4 && str_eq(cli_arg(3), "client")
    let deadline = clock_monotonic_ns() + 2000000000
    let mut sock = -1
    while sock < 0 && clock_monotonic_ns() < deadline
      sock = net_unix_connect(path, 500)
    end
    assert sock > 0 && client_request(sock) && client_stream(sock)
    assert net_close(sock)
    return exit_code(0)
  end
  let listener = net_unix_listen(path)
  if listener < 0
    return exit_code(65)
  end
  assert net_unix_listen(path) < 0
  let wrong = net_unix_connect(path, 500)
  assert wrong > 0
  assert unix_accept(listener, 500, unix_uid() + 1, unix_pid()) < 0
  assert net_close(wrong)
  let wrongpid = net_unix_connect(path, 500)
  assert wrongpid > 0
  assert unix_accept(listener, 500, unix_uid(), unix_pid() + 1) < 0
  assert net_close(wrongpid)
  let client = net_unix_connect(path, 500)
  assert client > 0 && client_request(client)
  let peer = unix_accept(listener, 500, unix_uid(), unix_pid())
  assert peer > 0 && dispatch(peer, wal)
  assert net_close(peer) && client_stream(client) && net_close(client)
  assert net_close(listener) && !fs_exists(path)
  let tcp = net_tcp_listen("localhost", 0)
  let incoming = http_client("localhost", net_tcp_local_port(tcp), 500, "GET", "/health", "X-Test: hello\r\n", "")
  let conn = net_tcp_accept(tcp, 500)
  assert incoming > 0 && conn > 0
  assert dispatch(conn, wal) && net_close(conn)
  let reply = http_head(incoming, false, 500)
  assert str_eq(http_text(incoming, http_frame(reply, false), 500, ""), "ok")
  assert net_close(incoming) && net_close(tcp)
  print_line("peer checks, POST, two SSE chunks, WAL, unlink and TCP GET passed")
  return exit_code(0)
end
