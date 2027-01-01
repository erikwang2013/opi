// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 候选管道（v3）握手认证：客户端先验证服务端确实持有当前用户的
//! `%LOCALAPPDATA%\opi\control.token`，服务端也同样验证客户端，认证完成前不交换
//! show/commit_text/ctl。固定全局管道名可被本地恶意进程抢占，静态令牌又会泄露给
//! 抢占者，所以使用 token + 双方随机 nonce 的 SHA-256 挑战应答。

use std::path::PathBuf;
use std::time::{Duration, Instant};

use sha2::{Digest, Sha256};
use windows::Win32::Security::Cryptography::{BCRYPT_USE_SYSTEM_PREFERRED_RNG, BCryptGenRandom};
use windows::Win32::Storage::FileSystem::ReadFile;
use windows::Win32::System::Pipes::PeekNamedPipe;

use crate::candidate_pipe::{PipeHandle, write_all};

const AUTH_TIMEOUT: Duration = Duration::from_millis(800);
const MAX_AUTH_LINE: usize = 4096;

fn hex_encode(bytes: &[u8]) -> String {
    hex::encode(bytes)
}

fn sha256_hex(text: &str) -> String {
    hex_encode(&Sha256::digest(text.as_bytes()))
}

fn token() -> Option<String> {
    let base = std::env::var_os("LOCALAPPDATA")?;
    let path = PathBuf::from(base).join("opi").join("control.token");
    let raw = std::fs::read_to_string(path).ok()?;
    let token = raw.trim().to_ascii_lowercase();
    if token.len() == 64 && token.bytes().all(|b| b.is_ascii_hexdigit()) {
        Some(token)
    } else {
        None
    }
}

fn random_nonce() -> Option<String> {
    let mut bytes = [0u8; 16];
    let status = unsafe { BCryptGenRandom(None, &mut bytes, BCRYPT_USE_SYSTEM_PREFERRED_RNG) };
    if status.0 != 0 {
        return None;
    }
    Some(hex_encode(&bytes))
}

fn is_hex(value: &str, len: usize) -> bool {
    value.len() == len && value.bytes().all(|b| b.is_ascii_hexdigit())
}

fn read_line(handle: PipeHandle, pending: &mut Vec<u8>, deadline: Instant) -> Option<String> {
    let mut buf = [0u8; 512];
    loop {
        if let Some(pos) = pending.iter().position(|&b| b == b'\n') {
            let line = String::from_utf8(pending[..pos].to_vec()).ok()?;
            pending.drain(..=pos);
            return Some(line);
        }
        if pending.len() > MAX_AUTH_LINE {
            return None;
        }
        let mut avail = 0u32;
        if unsafe { PeekNamedPipe(handle.0, None, 0, None, Some(&mut avail), None) }.is_err() {
            return None;
        }
        if avail > 0 {
            let mut got = 0u32;
            let take = usize::min(buf.len(), avail as usize);
            let ok = unsafe { ReadFile(handle.0, Some(&mut buf[..take]), Some(&mut got), None) };
            if ok.is_err() || got == 0 {
                return None;
            }
            pending.extend_from_slice(&buf[..got as usize]);
            continue;
        }
        if Instant::now() >= deadline {
            return None;
        }
        std::thread::sleep(Duration::from_millis(2));
    }
}

/// 在已连接（PIPE_NOWAIT）的新管道上完成双向挑战应答；失败必须关闭句柄重连。
pub(crate) fn authenticate(handle: PipeHandle) -> bool {
    let Some(token) = token() else {
        return false;
    };
    let Some(client_nonce) = random_nonce() else {
        return false;
    };
    let mut pending = Vec::new();
    let deadline = Instant::now() + AUTH_TIMEOUT;
    let Some(challenge) = read_line(handle, &mut pending, deadline) else {
        return false;
    };
    let Ok(value) = serde_json::from_str::<serde_json::Value>(&challenge) else {
        return false;
    };
    if value.get("type").and_then(|v| v.as_str()) != Some("auth_challenge") {
        return false;
    }
    let Some(server_nonce) = value
        .get("nonce")
        .and_then(|v| v.as_str())
        .filter(|v| is_hex(v, 32))
    else {
        return false;
    };
    let proof = sha256_hex(&format!("opi-pipe-client:{token}:{server_nonce}"));
    let reply =
        format!("{{\"nonce\":\"{client_nonce}\",\"proof\":\"{proof}\",\"type\":\"auth\"}}\n");
    if !write_all(handle, reply.as_bytes()) {
        return false;
    }
    let Some(accepted) = read_line(handle, &mut pending, deadline) else {
        return false;
    };
    let Ok(ok) = serde_json::from_str::<serde_json::Value>(&accepted) else {
        return false;
    };
    if ok.get("type").and_then(|v| v.as_str()) != Some("auth_ok") {
        return false;
    }
    let expected = sha256_hex(&format!(
        "opi-pipe-server:{token}:{server_nonce}:{client_nonce}"
    ));
    ok.get("proof")
        .and_then(|v| v.as_str())
        .is_some_and(|got| got.eq_ignore_ascii_case(&expected))
}
