// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 候选管道的句柄包装、断开与写帧（从 `candidate_io.rs` 拆出守 500 行）。

use std::sync::Mutex;

use windows::Win32::Foundation::{CloseHandle, HANDLE};
use windows::Win32::Storage::FileSystem::WriteFile;

/// 管道句柄的 Send+Sync 包装：windows-rs 的 HANDLE 是裸指针（非 Sync），
/// 而读写跨线程使用（按键线程写 + 读线程阻塞读），此处显式承诺线程安全。
/// 句柄自身不可拷贝到别的进程，跨线程共享同一连接是安全的。
#[derive(Clone, Copy, PartialEq, Eq)]
pub(crate) struct PipeHandle(pub(crate) HANDLE);
unsafe impl Send for PipeHandle {}
unsafe impl Sync for PipeHandle {}

/// 断开连接：仅当 `handle` 仍是当前持有的那个才关句柄并清空 conn
/// （写线程可能已换过句柄，关错就断了别人的连接）。返回 false = 锁中毒，
/// 调用方（读线程）应退出。
pub(crate) fn disconnect(conn: &Mutex<Option<PipeHandle>>, handle: PipeHandle) -> bool {
    match conn.lock() {
        Ok(mut guard) => {
            if *guard == Some(handle) {
                unsafe { CloseHandle(handle.0) }.ok();
                *guard = None;
            }
            true
        }
        Err(_) => false,
    }
}

/// 写一段完整帧（仅 writer 线程调用；帧间串行由单写线程保证）。
/// 部分写循环（0.62 的 WriteFile 是切片签名）。
pub(crate) fn write_all(handle: PipeHandle, bytes: &[u8]) -> bool {
    let mut done = 0usize;
    while done < bytes.len() {
        let mut written = 0u32;
        let ok = unsafe { WriteFile(handle.0, Some(&bytes[done..]), Some(&mut written), None) };
        if ok.is_err() || written == 0 {
            return false;
        }
        done += written as usize;
    }
    true
}
