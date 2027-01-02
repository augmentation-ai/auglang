module std_crypto
fn crypto_sha256(data: Bytes) -> Str effect[Pure]
  return sha256_bytes(data)
end
fn crypto_sha256_file(path: Str) -> Str effect[Io]
  return sha256_file(path)
end
fn crypto_blake3(data: Bytes) -> Str effect[Pure]
  return blake3_bytes(data)
end
