/* SPDX-License-Identifier: Apache-2.0
 * Application-supplied ABI. Positive handles are local to the calling process.
 * Backend 1 VAAPI, 2 NVENC, 3 MediaCodec. Codec 1 H.264, 2 AV1.
 * Surfaces use 1 RGBA8 or 2 NV12. Zero means success for status calls.
 * Negative values mean unsupported or failed. Caller owns all handles.
 */
int media_open(int backend, int codec, int width, int height);
int media_submit(int session, int surface, int timestamp_ms);
int media_receive(int session, int destination, int capacity);
int media_import(int backend, int resource, int format, int stride);
int media_present(int surface, int target, int fence);
int media_wait(int fence, int timeout_ms);
int media_release(int handle);
