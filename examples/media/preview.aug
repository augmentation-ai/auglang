module preview
import std.media

fn main() -> Int effect[Io]
  let rgb = hex"ff000000ff00"
  let png = png_encode(rgb, 2, 1, 3)
  assert view_equal(png_decode(png), rgb)
  assert fs_write_atomic(cli_arg(1), png)
  return exit_code(0)
end
