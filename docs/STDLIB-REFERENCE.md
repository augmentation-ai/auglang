# Standard library field guide

Look in `stdlib` for module sources.
Use `import std.http` and `import std.unicode` for the
[streaming example](../examples/systems/mini_http.aug). Use Linux and
the default C11 backend for these system calls.

## Sockets and frames

1. `std.net` supplies `tcp_listen(bind_addr, port)`, `tcp_local_port`,
   `tcp_accept(handle, timeout_ms)` and `tcp_connect(host, port, timeout_ms)`.
   Use `sock_read` with a byte limit. Check `sock_write_all` and `sock_close`.
2. For Linux AF_UNIX use `net_unix_listen(path)` in a canonical,
   owner-only directory with mode 0700. Use a short absolute socket path.
   Connect with `net_unix_connect(path, ms)`. `unix_accept(listener, ms, uid, pid)`
   checks SO_PEERCRED against the expected peer. Reject negative handles.
   `net_close` on the listener cleans up its own socket. Never remove an
   occupied path to make room.
3. For HTTP/1.1 call `http_client(host, port, ms, method, path, headers, body)`.
   Pass an empty string for no extra fields. End each custom field with
   CRLF. Read `http_head(fd, false, ms)` for a response or pass `true`
   for a request. Route by `http_method`, `http_path` and `http_query`.
   `http_header(head, name)` looks up a field. Limit heads to 8192 bytes
   and 64 fields.
4. `http_frame(head, request)` gives a length, -1 for invalid framing or
   -2 for chunked. Reject invalid input. `http_text(fd, size, ms, failure)`
   buffers up to 65536 bytes. Choose a distinguishable failure marker.
   For streaming, call `http_chunk_size`, check it and call `http_chunk_data`
   for each chunk including the terminating zero. Keep an overall deadline.
5. For server-sent events call `sse_start(fd)`, `sse_event(fd, data)`
   per event and `sse_end(fd)`. Stop on a failed write and close both
   endpoints. Frame boundaries and application events can differ.

## Text, files and processes

| Task | API and boundary |
|---|---|
| Iterate UTF-8 | At byte offset `i` read `codepoint(s, i)`, advance via `char_next(s, i)`. Require progress and stop at `str_len(s)`. |
| Slice text | `grapheme_slice(s, first, stop)` uses Unicode 15.0 grapheme boundaries with an exclusive stop. `str_slice` uses bytes. |
| JSON | `json_quote` and `json_unquote` encode and decode string tokens including surrogate pairs. Keep embedded NUL out of Str. `std.json` offers `json_str`, `json_int` and `json_bool`. Defaults can mask missing fields. |
| Persist | `std.fs` exposes `fs_read_all` and `fs_write_all_atomic(path, data)`. Check the Bool result. Atomic replacement alone cannot serialize concurrent writers. |
| Execute | `std.proc` offers `run_argv(exe, args_nl, cwd, timeout_ms)`. Use an explicit executable and newline-separated arguments. Reject newlines in individual values. |
| Digest | `sha256_bytes` hashes bytes. Keep the reference digest separate from mutable data. |

## Storage and transport scope

The native database example uses `auglang-db`. Its ACID transaction model
uses MVCC snapshots, conditional writes and a synced write-ahead log
on compatible local filesystems. Start a transaction, read versions,
stage each `db_put_if_version` and commit together. Retry a conflict
from a fresh snapshot. Include a shared guard key for cross-key
invariants to prevent write skew. BLAKE3 content addresses and Merkle
proofs identify committed content. See the [database guide](VERSIONED-DATABASE.md)
for recovery. `auglang db-bench --records 100 --queries 10` runs a
small benchmark. `db-verify-wal` targets a separate log format.

Plain `std.http` does not negotiate TLS. A separate Linux extension
demonstrated epoll and TLS 1.3 with OpenSSL 3.5.7 negotiating
X25519MLKEM768. That extension requires its own dependencies and
verification. Keep cleartext examples on loopback.

See [media and formats](MEDIA-AND-FORMATS.md) for codec limits and binary examples.
