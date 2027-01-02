module db_versions

extern fn db_store_open(path: Str) -> Int effect[Io] safety[Safe]
extern fn db_snapshot_begin(handle: Int) -> Int effect[ReadOnly] safety[Safe]
extern fn db_snapshot_version(view: Int, key: Str) -> Int effect[ReadOnly] safety[Safe]
extern fn db_snapshot_matches(view: Int, key: Str, text: Str) -> Int effect[ReadOnly] safety[Safe]
extern fn db_cas(handle: Int, key: Str, version: Int, text: Str) -> Int effect[Mutate] safety[Safe]
extern fn db_tx_begin(handle: Int) -> Int effect[Mutate] safety[Safe]
extern fn db_put_if_version(tx: Int, key: Str, version: Int, text: Str) -> Int effect[Mutate] safety[Safe]
extern fn db_put_record_i64(tx: Int, key: Str, version: Int, schema_name: Str, value: Int) -> Int effect[Mutate] safety[Safe]
extern fn db_record_matches_i64(view: Int, key: Str, schema_name: Str, value: Int) -> Int effect[ReadOnly] safety[Safe]
extern fn db_tx_commit(tx: Int) -> Int effect[Mutate] safety[Safe]
extern fn db_release(handle: Int) -> Int effect[Mutate] safety[Safe]

fn main() -> Int effect[Io, Mutate, ReadOnly]
  let handle = db_store_open(":memory:")
  let before = db_snapshot_begin(handle)
  let first = db_cas(handle, "color", 0, "red")
  let tx = db_tx_begin(handle)
  let staged = db_put_if_version(tx, "color", first, "green")
  let typed = db_put_record_i64(tx, "count", 0, "Counter", -7)
  let second = db_tx_commit(tx)
  let after = db_snapshot_begin(handle)
  let conflict = db_cas(handle, "color", first, "blue")
  let result = db_snapshot_matches(after, "color", "green") + db_record_matches_i64(after, "count", "Counter", -7) + second - conflict + staged + typed + db_snapshot_version(before, "color")
  let _ = db_release(before)
  let _ = db_release(after)
  let _ = db_release(handle)
  return result
end
