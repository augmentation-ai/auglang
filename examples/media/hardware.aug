module hw

extern fn media_open(backend: Int, codec: Int, width: Int, height: Int) -> Int effect[Mutate] safety[UnsafeFfi] c_symbol "media_open"

extern fn media_submit(session: Int, surface: Int, timestamp_ms: Int) -> Int effect[Mutate] safety[UnsafeFfi] c_symbol "media_submit"

extern fn media_receive(session: Int, destination: Int, capacity: Int) -> Int effect[Mutate] safety[UnsafeFfi] c_symbol "media_receive"

extern fn media_import(backend: Int, resource: Int, format: Int, stride: Int) -> Int effect[Mutate] safety[UnsafeFfi] c_symbol "media_import"

extern fn media_present(surface: Int, target: Int, fence: Int) -> Int effect[Mutate] safety[UnsafeFfi] c_symbol "media_present"

extern fn media_wait(fence: Int, timeout_ms: Int) -> Int effect[Mutate] safety[UnsafeFfi] c_symbol "media_wait"

extern fn media_release(handle: Int) -> Int effect[Mutate] safety[UnsafeFfi] c_symbol "media_release"
