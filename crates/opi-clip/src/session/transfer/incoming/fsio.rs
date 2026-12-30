// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

//! 入站传输的磁盘辅助：建目录/建 `.part`/防符号链接/原子替换与回滚
//! （从 incoming.rs 拆出守 500 行门禁）。

use super::*;
use std::fs::{self, OpenOptions};
use std::io;
use std::path::{Component, Path, PathBuf};

pub(super) fn prepare(
    files: &[TransferFileInfo],
    save_dir: &Path,
) -> Result<Vec<Option<PathBuf>>, String> {
    fs::create_dir_all(save_dir).map_err(|e| format!("create save_dir: {e}"))?;
    let mut parts = Vec::with_capacity(files.len());
    for file in files {
        // offer 已在 handle_offer 校验过；这里再验一次，确保 prepare 自身不越界。
        transfer::validate_relative_path(&file.relative_path).map_err(|e| e.to_string())?;
        let target = save_dir.join(&file.relative_path);
        if file.is_dir {
            ensure_dir_safe(save_dir, Path::new(&file.relative_path))
                .map_err(|e| format!("create dir: {e}"))?;
            parts.push(None);
            continue;
        }
        if let Some(parent) = Path::new(&file.relative_path).parent() {
            ensure_dir_safe(save_dir, parent).map_err(|e| format!("create parent: {e}"))?;
        }
        let part = part_path(&target);
        // 拒绝预置的符号链接，避免把 .part 写入其他文件（如 ~/.bashrc）。
        if let Ok(meta) = fs::symlink_metadata(&part)
            && meta.file_type().is_symlink()
        {
            return Err("part path is a symlink".into());
        }
        open_part_for_write(&part).map_err(|e| format!("create part: {e}"))?;
        parts.push(Some(part));
    }
    Ok(parts)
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
        .create(true)
        .truncate(true)
        .custom_flags(libc::O_NOFOLLOW)
        .open(path)
}

#[cfg(not(unix))]
fn open_part_for_write(path: &Path) -> io::Result<fs::File> {
    if let Ok(meta) = fs::symlink_metadata(path)
        && meta.file_type().is_symlink()
    {
        return Err(io::Error::new(
            io::ErrorKind::InvalidInput,
            "part path is a symlink",
        ));
    }
    OpenOptions::new()
        .write(true)
        .create(true)
        .truncate(true)
        .open(path)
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
    let mut replaced: Vec<(PathBuf, Option<PathBuf>)> = Vec::new();
    let result = (|| -> io::Result<()> {
        for (index, (file, part)) in incoming.files.iter().zip(&incoming.parts).enumerate() {
            let Some(part) = part else {
                continue;
            };
            let target = incoming.save_dir.join(&file.relative_path);
            let backup = if target.exists() {
                let bak = backup_path(part, index);
                fs::rename(&target, &bak)?;
                Some(bak)
            } else {
                None
            };
            if let Err(error) = fs::rename(part, &target) {
                // 当前文件改名失败：先把刚挪走的旧目标放回原位。
                if let Some(bak) = backup {
                    let _ = fs::rename(&bak, &target);
                }
                return Err(error);
            }
            replaced.push((target, backup));
        }
        Ok(())
    })();
    if result.is_err() {
        // 多文件回滚：已替换的目标删掉，旧文件放回。
        for (target, backup) in replaced.into_iter().rev() {
            let _ = fs::remove_file(&target);
            if let Some(bak) = backup {
                let _ = fs::rename(&bak, &target);
            }
        }
        return result;
    }
    for (_, backup) in replaced {
        if let Some(bak) = backup {
            let _ = fs::remove_file(bak);
        }
    }
    Ok(())
}

fn backup_path(part: &Path, index: usize) -> PathBuf {
    let mut name = part.as_os_str().to_owned();
    name.push(format!(".replaced-{index}"));
    PathBuf::from(name)
}

fn part_path(target: &Path) -> PathBuf {
    let mut name = target.as_os_str().to_owned();
    name.push(".part");
    PathBuf::from(name)
}
