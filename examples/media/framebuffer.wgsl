// SPDX-License-Identifier: Apache-2.0
// Bind a sampled RGBA input and a distinct storage output.
@group(0) @binding(0) var src: texture_2d<f32>;
@group(0) @binding(1) var dst: texture_storage_2d<rgba8unorm, write>;
@compute @workgroup_size(8, 8)
fn main(@builtin(global_invocation_id) id: vec3<u32>) {
  if (all(id.xy < textureDimensions(src, 0)) && all(id.xy < textureDimensions(dst))) {
    let pos = vec2<i32>(id.xy);
    textureStore(dst, pos, textureLoad(src, pos, 0));
  }
}
