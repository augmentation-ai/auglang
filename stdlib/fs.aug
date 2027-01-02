module std_fs
fn fs_write(path: Str, data: Str) -> Unit effect[Io]
  return write_text(path, data)
end
fn fs_read(path: Str) -> Str effect[Io]
  return read_text(path)
end
fn fs_copy(src: Str, dst: Str) -> Unit effect[Io]
  return fs_write(dst, fs_read(src))
end
fn fs_read_all(path: Str) -> Bytes effect[Io]
  return fs_read_bytes(path)
end
fn fs_write_all_atomic(path: Str, data: Bytes) -> Bool effect[Io]
  return fs_write_atomic(path, data)
end
fn fs_dir_entries(path: Str) -> Str effect[Io]
  return fs_list_dir(path)
end
fn fs_stat_nofollow(path: Str) -> List[Int] effect[Io]
  return fs_lstat(path)
end
fn fs_canonical(path: Str) -> Str effect[Io]
  return fs_realpath(path)
end
fn fs_has_path(path: Str) -> Bool effect[Io]
  return fs_exists(path)
end
fn fs_make_dirs(path: Str) -> Bool effect[Io]
  return fs_mkdir_all(path)
end
fn fs_set_mode(path: Str, mode: Int) -> Bool effect[Io]
  return fs_chmod_mode(path, mode)
end
fn fs_lock(lock_path: Str) -> Int effect[Io]
  return fs_flock_lock(lock_path)
end
fn fs_unlock(handle: Int) -> Bool effect[Io]
  return fs_flock_unlock(handle)
end
fn fs_append_ex(path: Str, lock_path: Str, data: Bytes) -> Bool effect[Io]
  return fs_append_locked(path, lock_path, data)
end
fn fs_move_atomic(src: Str, dst: Str) -> Bool effect[Io]
  return fs_rename_atomic(src, dst)
end
