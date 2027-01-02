module std_json
fn json_str(doc: Str, key: Str) -> Str effect[Pure]
  return json_get_str(doc, key)
end
fn json_int(doc: Str, key: Str, default_val: Int) -> Int effect[Pure]
  return json_get_int(doc, key, default_val)
end
fn json_bool(doc: Str, key: Str, default_val: Bool) -> Bool effect[Pure]
  return json_get_bool(doc, key, default_val)
end
