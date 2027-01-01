// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 入站传输的磁盘辅助：独占临时目录、唯一落点、防符号链接与回滚
//! （从 incoming.rs 拆出守 500 行门禁）。

use super::*;
use std::fs::{self, OpenOptions};
use std::io;
use std::path::{Component, Path, PathBuf};

pub(super) fn prepare(
    files: &[TransferFileInfo],
    save_dir: &Path,
) -> Result<(PathBuf, Vec<Option<PathBuf>>), String> {
    fs::create_dir_all(save_dir).map_err(|e| format!("create save_dir: {e}"))?;
    let work_dir = create_work_dir(save_dir).map_err(|e| format!("create work_dir: {e}"))?;
    let result = (|| -> Result<Vec<Option<PathBuf>>, String> {
        let mut parts = Vec::with_capacity(files.len());
        for (index, file) in files.iter().enumerate() {
            // offer 已在 handle_offer 校验过；这里再验一次，确保 prepare 自身不越界。
            transfer::validate_relative_path(&file.relative_path).map_err(|e| e.to_string())?;
            if file.is_dir {
                ensure_dir_safe(save_dir, Path::new(&file.relative_path))
                    .map_err(|e| format!("create dir: {e}"))?;
                parts.push(None);
                continue;
            }
            if let Some(parent) = Path::new(&file.relative_path).parent() {
                ensure_dir_safe(save_dir, parent).map_err(|e| format!("create parent: {e}"))?;
            }
            // 每次传输独占隐藏工作目录，绝不碰用户已有的 `<name>.part`。
            let part = work_dir.join(index.to_string());
            open_part_for_write(&part).map_err(|e| format!("create part: {e}"))?;
            parts.push(Some(part));
        }
        Ok(parts)
    })();
    match result {
        Ok(parts) => Ok((work_dir, parts)),
        Err(error) => {
            let _ = fs::remove_dir_all(&work_dir);
            Err(error)
        }
    }
}

/// 在保存目录下建立本次传输独占的临时目录（随机名 + create_dir 独占）。
fn create_work_dir(save_dir: &Path) -> io::Result<PathBuf> {
    for _ in 0..16 {
        let mut bytes = [0u8; 8];
        getrandom::fill(&mut bytes).map_err(|e| io::Error::other(format!("random: {e}")))?;
        let dir = save_dir.join(format!(".opi-part-{}", hex::encode(bytes)));
        match fs::create_dir(&dir) {
            Ok(()) => return Ok(dir),
            Err(e) if e.kind() == io::ErrorKind::AlreadyExists => continue,
            Err(e) => return Err(e),
        }
    }
    Err(io::Error::new(
        io::ErrorKind::AlreadyExists,
        "could not allocate transfer work dir",
    ))
}

/// 逐级创建相对保存目录的父目录，拒绝路径上的既有符号链接。
fn ensure_dir_safe(root: &Path, relative: &Path) -> io::Result<()> {
    let mut cur = root.to_path_buf();
    for comp in relative.components() {
        let Component::Normal(seg) = comp else {
            continue;
        };
        cur.push(seg);
        match fs::symlink_metadata(&cur) {
            Ok(meta) if meta.file_type().is_symlink() => {
                return Err(io::Error::new(
                    io::ErrorKind::InvalidInput,
                    "parent path contains a symlink",
                ));
            }
            Ok(meta) if !meta.is_dir() => {
                return Err(io::Error::new(
                    io::ErrorKind::AlreadyExists,
                    "parent path is not a directory",
                ));
            }
            Ok(_) => {}
            Err(e) if e.kind() == io::ErrorKind::NotFound => fs::create_dir(&cur)?,
            Err(e) => return Err(e),
        }
    }
    Ok(())
}

#[cfg(unix)]
fn open_part_for_write(path: &Path) -> io::Result<fs::File> {
    use std::os::unix::fs::OpenOptionsExt;
    OpenOptions::new()
        .write(true)
        .create_new(true)
        .custom_flags(libc::O_NOFOLLOW)
        .open(path)
}

#[cfg(not(unix))]
fn open_part_for_write(path: &Path) -> io::Result<fs::File> {
    OpenOptions::new().write(true).create_new(true).open(path)
}

#[cfg(unix)]
pub(super) fn open_part_for_append_write(path: &Path) -> io::Result<fs::File> {
    use std::os::unix::fs::OpenOptionsExt;
    OpenOptions::new()
        .write(true)
        .custom_flags(libc::O_NOFOLLOW)
        .open(path)
}

#[cfg(not(unix))]
pub(super) fn open_part_for_append_write(path: &Path) -> io::Result<fs::File> {
    if let Ok(meta) = fs::symlink_metadata(path)
        && meta.file_type().is_symlink()
    {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "part path is a symlink",
        ));
    }
    OpenOptions::new().write(true).open(path)
}

pub(super) fn finish_incoming(incoming: &Incoming) -> io::Result<()> {
    let mut created: Vec<PathBuf> = Vec::new();
    let result = (|| -> io::Result<()> {
        for (file, part) in incoming.files.iter().zip(&incoming.parts) {
            let Some(part) = part else {
                continue;
            };
            let target = unique_target(incoming.save_dir.join(&file.relative_path))?;
            fs::rename(part, &target)?;
            created.push(target);
        }
        Ok(())
    })();
    if let Err(error) = result {
        for path in created.into_iter().rev() {
            let _ = fs::remove_file(path);
        }
        return Err(error);
    }
    let _ = fs::remove_dir_all(&incoming.work_dir);
    Ok(())
}

/// 目标已存在时改用 `stem (1).ext`，绝不覆盖用户已有文件。
fn unique_target(target: PathBuf) -> io::Result<PathBuf> {
    match fs::symlink_metadata(&target) {
        Err(e) if e.kind() == io::ErrorKind::NotFound => return Ok(target),
        Err(e) => return Err(e),
        Ok(_) => {}
    }
    let parent = target
        .parent()
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "target has no parent"))?;
    let name = target
        .file_name()
        .and_then(|n| n.to_str())
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "target name is not UTF-8"))?;
    let (stem, ext) = match name.rfind('.') {
        Some(i) if i > 0 => (&name[..i], &name[i..]),
        _ => (name, ""),
    };
    for i in 1..=9999 {
        let candidate = parent.join(format!("{stem} ({i}){ext}"));
        match fs::symlink_metadata(&candidate) {
            Err(e) if e.kind() == io::ErrorKind::NotFound => return Ok(candidate),
            Ok(_) => {}
            Err(e) => return Err(e),
        }
    }
    Err(io::Error::new(
        io::ErrorKind::AlreadyExists,
        "no free destination name",
    ))
}
