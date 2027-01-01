// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 「属性设置」的 Windows 入口：把设置窗拉起来（`ITfFnConfigure::Show` 的执行体）。
//!
//! 【契约来自文档，本机无法验证】Text Services（控制面板里那一页）取本接口的办法是
//! `CoCreateInstance(CLSID_TEXT_SERVICE, IID_ITfFnConfigure)` ⇒ **它必须实现在我们的
//! 服务对象上** —— `tsf.rs` 的 `#[implement]` 列表里因此加了 `ITfFunction` +
//! `ITfFnConfigure`（前者是后者的基接口）。**不涉及** `ITfFunctionProvider` /
//! `ITFSourceSingle::AdviseSingleSink` 那一路：那条是给「暴露自定义函数对象」用的，
//! 配置对话框这条按 MSDN 的 `ITfFnConfigure` 页面走 `CoCreateInstance`。
//! 【验证边界】与 `langbar.rs` 同档：本机只能过
//! `cargo check --target x86_64-pc-windows-msvc`（证接口名/签名与 windows crate 相符），
//! **不证明**控制面板真的会调它、更不证明窗口拉得起来。
//!
//! 候选表的判定在 `settings_exe.rs`（平台中立、有主机单测）；本文件只剩 Win32 那一步。

use std::path::{Path, PathBuf};

use windows::Win32::Foundation::{CloseHandle, HANDLE};
use windows::Win32::Security::{
    DuplicateTokenEx, GetTokenInformation, SecurityImpersonation, TOKEN_ALL_ACCESS,
    TOKEN_ELEVATION, TokenElevation, TokenPrimary,
};
use windows::Win32::System::Threading::{
    CreateProcessW, CreateProcessWithTokenW, GetCurrentProcess, LOGON_WITH_PROFILE, OpenProcess,
    OpenProcessToken, PROCESS_INFORMATION, PROCESS_QUERY_LIMITED_INFORMATION, STARTUPINFOW,
};
use windows::Win32::UI::WindowsAndMessaging::{GetShellWindow, GetWindowThreadProcessId};
use windows::core::{PCWSTR, PWSTR};

use crate::settings_exe::{SETTINGS_EXE, candidates};

/// 拉起设置窗。`Err` = 拉不起来（调用方转成 E_FAIL；**不弹任何 UI** —— 宁可这一次
/// 不响，也不弹一个空窗或错误框）。
pub fn launch_settings() -> Result<(), String> {
    let dll = crate::com_server::own_module_path().ok().map(PathBuf::from);
    let dll_dir = dll.as_deref().and_then(Path::parent);
    let local = std::env::var_os("LOCALAPPDATA");
    let all = candidates(dll_dir, local.as_deref());
    let exe = all
        .iter()
        .find(|p| p.is_file())
        .ok_or_else(|| {
            let tried = all
                .iter()
                .map(|p| p.display().to_string())
                .collect::<Vec<_>>()
                .join(" / ");
            format!("找不到 {SETTINGS_EXE}（找过：{tried}）")
        })?
        .clone();

    // ⚠️ 命令行必须带 `--settings`：Windows 上**无参数 = 候选窗**（Linux 上无参数才进
    // 设置窗，见 Main.kt）。CreateProcessW 要的是**可写**缓冲区，故 vector 末尾加 NUL。
    let mut cmd: Vec<u16> = format!("\"{}\" --settings", exe.display())
        .encode_utf16()
        .chain(std::iter::once(0))
        .collect();
    let si = STARTUPINFOW {
        cb: std::mem::size_of::<STARTUPINFOW>() as u32,
        ..Default::default()
    };
    let pi = launch(cmd.as_mut_ptr(), &si)?;
    // 只要拉起来，不跟踪它 —— 句柄不关就是泄漏（每点一次「属性」漏两个）。
    // SAFETY: 两个句柄来自刚刚成功的创建调用，尚未关闭。
    unsafe {
        let _ = CloseHandle(pi.hProcess);
        let _ = CloseHandle(pi.hThread);
    }
    Ok(())
}

fn is_elevated() -> bool {
    // SAFETY: 全部是只读查询，句柄均在返回前关闭。
    unsafe {
        let mut token = HANDLE::default();
        if OpenProcessToken(
            GetCurrentProcess(),
            windows::Win32::Security::TOKEN_QUERY,
            &mut token,
        )
        .is_err()
        {
            return false;
        }
        let mut elevation = TOKEN_ELEVATION::default();
        let mut len = 0u32;
        let ok = GetTokenInformation(
            token,
            TokenElevation,
            Some(&mut elevation as *mut _ as *mut core::ffi::c_void),
            std::mem::size_of::<TOKEN_ELEVATION>() as u32,
            &mut len,
        )
        .is_ok();
        let _ = CloseHandle(token);
        ok && elevation.TokenIsElevated != 0
    }
}

/// 用桌面 Explorer 的令牌（通常为中完整性普通用户）启动设置窗，避免 TSF 宿主
/// 以管理员身份运行时把设置窗也提权（更新文件打开、解压/删除用户目录均会受影响）。
fn launch_de_elevated(cmdline: *mut u16, si: &STARTUPINFOW) -> Result<PROCESS_INFORMATION, String> {
    // SAFETY: 指针在调用期间有效；令牌/进程句柄均在返回前关闭。
    unsafe {
        let shell = GetShellWindow();
        if shell.0.is_null() {
            return Err("找不到桌面 shell 窗口，拒绝以管理员权限启动设置".into());
        }
        let mut pid = 0u32;
        GetWindowThreadProcessId(shell, Some(&mut pid));
        if pid == 0 {
            return Err("取不到桌面 shell 进程".into());
        }
        let process = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, false, pid)
            .map_err(|e| format!("OpenProcess(shell) 失败：{e}"))?;
        let mut token = HANDLE::default();
        let opened = OpenProcessToken(process, TOKEN_ALL_ACCESS, &mut token);
        let _ = CloseHandle(process);
        opened.map_err(|e| format!("OpenProcessToken(shell) 失败：{e}"))?;
        let mut primary = HANDLE::default();
        let duped = DuplicateTokenEx(
            token,
            TOKEN_ALL_ACCESS,
            None,
            SecurityImpersonation,
            TokenPrimary,
            &mut primary,
        );
        let _ = CloseHandle(token);
        duped.map_err(|e| format!("DuplicateTokenEx(shell) 失败：{e}"))?;
        let mut pi = PROCESS_INFORMATION::default();
        let created = CreateProcessWithTokenW(
            primary,
            LOGON_WITH_PROFILE,
            PCWSTR::null(),
            Some(PWSTR(cmdline)),
            Default::default(),
            None,
            PCWSTR::null(),
            si,
            &mut pi,
        );
        let _ = CloseHandle(primary);
        created.map_err(|e| format!("CreateProcessWithTokenW 失败：{e}"))?;
        Ok(pi)
    }
}

fn launch(cmdline: *mut u16, si: &STARTUPINFOW) -> Result<PROCESS_INFORMATION, String> {
    if is_elevated() {
        // 提权宿主绝不能直接把设置窗也提权；失败就放弃本次拉起（用户可从开始菜单/设置打开）。
        return launch_de_elevated(cmdline, si);
    }
    let mut pi = PROCESS_INFORMATION::default();
    // SAFETY: 指针都指向本次调用期内存活的对象；lpApplicationName 传 null = 从
    // lpCommandLine 取路径（全局已加引号，路径含空格也安全）。
    unsafe {
        CreateProcessW(
            PCWSTR::null(),
            Some(PWSTR(cmdline)),
            None,
            None,
            false,
            Default::default(),
            None,
            PCWSTR::null(),
            si,
            &mut pi,
        )
    }
    .map_err(|e| format!("CreateProcessW 失败：{e}"))?;
    Ok(pi)
}
