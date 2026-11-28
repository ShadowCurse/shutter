const std = @import("std");
const log = @import("log.zig");

pub const fd_t = std.os.linux.fd_t;

pub const SystemError = error{
  EPERM,   // Operation not permitted
  ENOENT,  // No such file or directory
  ESRCH,   // No such process
  EINTR,   // Interrupted system call
  EIO,     // I/O error
  ENXIO,   // No such device or address
  E2BIG,   // Argument list too long
  ENOEXEC, // Exec format error
  EBADF,   // Bad file number
  ECHILD,  // No child processes
  EAGAIN,  // Try again
  ENOMEM,  // Out of memory
  EACCES,  // Permission denied
  EFAULT,  // Bad address
  ENOTBLK, // Block device required
  EBUSY,   // Device or resource busy
  EEXIST,  // File exists
  EXDEV,   // Cross-device link
  ENODEV,  // No such device
  ENOTDIR, // Not a directory
  EISDIR,  // Is a directory
  EINVAL,  // Invalid argument
  ENFILE,  // File table overflow
  EMFILE,  // Too many open files
  ENOTTY,  // Not a typewriter
  ETXTBSY, // Text file busy
  EFBIG,   // File too large
  ENOSPC,  // No space left on device
  ESPIPE,  // Illegal seek
  EROFS,   // Read-only file system
  EMLINK,  // Too many links
  EPIPE,   // Broken pipe
  EDOM,    // Math argument out of domain of func
  ERANGE,  // Math result not representable
};

fn syscall_ret_to_system_error(r: usize) SystemError!void {
  const ret: i64 = @bitCast(r);
  return switch (ret) {
    else => return,
    -1   => SystemError.EPERM,
    -2   => SystemError.ENOENT,
    -3   => SystemError.ESRCH,
    -4   => SystemError.EINTR,
    -5   => SystemError.EIO,
    -6   => SystemError.ENXIO,
    -7   => SystemError.E2BIG,
    -8   => SystemError.ENOEXEC,
    -9   => SystemError.EBADF,
    -10  => SystemError.ECHILD,
    -11  => SystemError.EAGAIN,
    -12  => SystemError.ENOMEM,
    -13  => SystemError.EACCES,
    -14  => SystemError.EFAULT,
    -15  => SystemError.ENOTBLK,
    -16  => SystemError.EBUSY,
    -17  => SystemError.EEXIST,
    -18  => SystemError.EXDEV,
    -19  => SystemError.ENODEV,
    -20  => SystemError.ENOTDIR,
    -21  => SystemError.EISDIR,
    -22  => SystemError.EINVAL,
    -23  => SystemError.ENFILE,
    -24  => SystemError.EMFILE,
    -25  => SystemError.ENOTTY,
    -26  => SystemError.ETXTBSY,
    -27  => SystemError.EFBIG,
    -28  => SystemError.ENOSPC,
    -29  => SystemError.ESPIPE,
    -30  => SystemError.EROFS,
    -31  => SystemError.EMLINK,
    -32  => SystemError.EPIPE,
    -33  => SystemError.EDOM,
    -34  => SystemError.ERANGE,
  };
}

fn copy_path_to_buffer(path: []const u8, buffer: []u8) [:0]const u8 {
  log.assert(
    @src(),
    !std.mem.containsAtLeastScalar(u8, path, 0, 1),
    "File path: {s} contains `0` byte",
    .{ path },
  );
  log.assert(@src(), path.len < buffer.len, "Path is too long: {d}", .{ path.len });
  @memcpy(buffer[0..path.len], path);
  buffer[path.len] = 0;
  return buffer[0..path.len :0];
}

pub fn open(path: []const u8, flags: std.os.linux.O, perm: std.os.linux.mode_t) SystemError!fd_t {
  var buffer: [std.posix.PATH_MAX]u8 = undefined;
  const p                            = copy_path_to_buffer(path, &buffer);

  const r = std.os.linux.open(p, flags, perm);
  try syscall_ret_to_system_error(r);
  return @intCast(r);
}

pub fn close(fd: fd_t) void {
  _ = std.os.linux.close(fd);
}

pub fn statx(fd: fd_t) SystemError!std.os.linux.Statx {
  var stx = std.mem.zeroes(std.os.linux.Statx);
  const r = std.os.linux.statx(
    fd,
    "\x00",
    std.os.linux.AT.EMPTY_PATH,
    .{ .SIZE = true },
    &stx,
  );

  try syscall_ret_to_system_error(r);
  return stx;
}

pub fn read(fd: fd_t, buf: []u8) SystemError!usize {
  const r = std.os.linux.read(fd, buf.ptr, buf.len);
  try syscall_ret_to_system_error(r);
  return r;
}

pub fn futex2_wait(uaddr: *const anyopaque, val: usize) SystemError!void {
  const r = std.os.linux.futex2_wait(
    uaddr,
    val,
    0xffffffff,
    .{ .size = .U32, .private = true },
    null,
    .MONOTONIC,
  );
  try syscall_ret_to_system_error(r);
}

pub fn futex2_wake(uaddr: *const anyopaque, nr_wake: i32) SystemError!void {
  const r = std.os.linux.futex2_wake(
    uaddr,
    0xffffffff,
    nr_wake,
    .{ .size = .U32, .private = true },
  );
  try syscall_ret_to_system_error(r);
}

pub const Time = struct {
  sec: u64,
  nsec: u64,
};
pub fn time_monotonic() SystemError!Time {
  var time: Time = undefined;
  const r        = std.os.linux.clock_gettime(std.os.linux.CLOCK.MONOTONIC, @ptrCast(&time));
  try syscall_ret_to_system_error(r);
  return time;
}

pub fn read_entire_file(
  comptime @"align": std.mem.Alignment,
  alloc: std.mem.Allocator,
  path: []const u8,
) (SystemError || std.mem.Allocator.Error)![]align(@"align".toByteUnits()) const u8 {
  const fd = try open(path, .{}, 0);
  defer close(fd);

  const stx        = try statx(fd);
  const content    = try alloc.alignedAlloc(u8, @"align", stx.size);
  const read_bytes = try read(fd, @ptrCast(content));
  log.assert(@src(), read_bytes == stx.size, "Read {d} out of {d}", .{ read_bytes, stx.size });
  return content;
}

pub fn epoll_create1(flags: u32) SystemError!fd_t {
  const r = std.os.linux.epoll_create1(flags);
  try syscall_ret_to_system_error(r);
  return @intCast(r);
}

pub fn epoll_ctl(epoll_fd: fd_t, op: u32, fd: fd_t, event: *std.os.linux.epoll_event) SystemError!void {
  const r = std.os.linux.epoll_ctl(epoll_fd, op, fd, event);
  try syscall_ret_to_system_error(r);
}

pub fn epoll_wait(epoll_fd: fd_t, events: []std.os.linux.epoll_event, timeout_ms: i32) SystemError!u32 {
  const r = std.os.linux.epoll_wait(epoll_fd, events.ptr, @intCast(events.len), timeout_ms);
  try syscall_ret_to_system_error(r);
  return @intCast(r);
}
