// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! TSF 轨用户词（学习结果）落盘（2027-01-01 补：Windows 此前只在内存里学习）。
//!
//! 文件 = `%LOCALAPPDATA%\opi\opi_user_words.json`（`dicts_dir` 的父目录 + 固定文件名，
//! 与 fcitx5 / Android / macOS 同一文件名同一 JSON 形状）。升级安装不动用户数据目录；
//! 卸载时安装器询问是否保留用户数据（`opi.iss`）。
//!
//! 语义与 fcitx5 轨一致：读 = `read_document` → `Engine::import_user_words`（合并、
//! 同词取 max、幂等）；写 = `export_user_words` → 原子写；坏文件/读失败返回 Err 交调用方
//! 记录，不 panic、不删用户文件。本模块平台中立（Linux 主机也能单测）。

use crate::logic::TsfLogic;
use std::path::{Path, PathBuf};

/// 用户词文件名（= `engine-data::user_words::FILE_NAME`）。
pub const FILE_NAME: &str = engine_data::user_words::FILE_NAME;

/// `dicts_dir` 的用户数据根（安装目录 `data` 或旧 `%LOCALAPPDATA%\opi`）+ 文件名。
pub fn path_from_dicts_dir(dicts_dir: &Path) -> PathBuf {
    crate::dict_path::data_root_from_dicts(dicts_dir).join(FILE_NAME)
}

/// 旧版路径（升级迁移读取回退）：`dicts_dir` 的父目录 + 文件名。
pub fn legacy_path_from_dicts_dir(dicts_dir: &Path) -> PathBuf {
    crate::dict_path::legacy_data_root_from_dicts(dicts_dir).join(FILE_NAME)
}

/// 读文件 → JSON；新位置缺失时回退旧位置；缺失或损坏返回 None（不删文件）。
pub fn load_json(dicts_dir: &Path) -> Option<String> {
    let path = path_from_dicts_dir(dicts_dir);
    let legacy_scoped = crate::dict_path::legacy_install_user_data_root_from_dicts(dicts_dir)
        .map(|base| base.join(FILE_NAME));
    let legacy_install = crate::dict_path::legacy_install_data_root_from_dicts(dicts_dir)
        .map(|base| base.join(FILE_NAME));
    let path = if path.is_file() {
        path
    } else if let Some(old) = legacy_scoped.filter(|old| old.is_file()) {
        old
    } else if let Some(old) = legacy_install.filter(|old| old.is_file()) {
        old
    } else {
        let legacy = legacy_path_from_dicts_dir(dicts_dir);
        if legacy.is_file() { legacy } else { path }
    };
    match engine_data::user_words::read_document(&path) {
        Ok(Some(json)) => Some(json),
        Ok(None) => None,
        Err(e) => {
            eprintln!("tsf-opi: user words read failed: {e}");
            None
        }
    }
}

/// 把文件里的用户词并入引擎（合并语义，幂等）；返回导入条数。
pub fn load_into(logic: &mut TsfLogic, dicts_dir: &Path) -> Result<usize, String> {
    let Some(json) = load_json(dicts_dir) else {
        return Ok(0);
    };
    logic.engine.import_user_words(&json)
}

/// 引擎当前用户词写盘（原子写）。返回是否实际写入（内容没变则不写）。
pub fn save_from(
    logic: &TsfLogic,
    dicts_dir: &Path,
    last: &mut Option<String>,
) -> Result<bool, String> {
    let json = logic.engine.export_user_words();
    if last.as_deref() == Some(json.as_str()) {
        return Ok(false);
    }
    let path = path_from_dicts_dir(dicts_dir);
    if let Some(parent) = path.parent()
        && !parent.as_os_str().is_empty()
    {
        std::fs::create_dir_all(parent).map_err(|e| format!("建用户数据目录失败: {e}"))?;
    }
    engine_data::user_words::atomic_write(&path, &json)?;
    *last = Some(json);
    Ok(true)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn temp_dir(tag: &str) -> PathBuf {
        let dir = std::env::temp_dir().join(format!(
            "opi-tsf-uw-{tag}-{}-{}",
            std::process::id(),
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .unwrap()
                .as_nanos()
        ));
        let _ = std::fs::remove_dir_all(&dir);
        std::fs::create_dir_all(&dir).unwrap();
        dir
    }

    #[test]
    fn path_is_sibling_of_dicts_dir() {
        assert_eq!(
            path_from_dicts_dir(Path::new("/x/opi/dicts")),
            PathBuf::from("/x/opi/opi_user_words.json")
        );
    }

    #[test]
    fn save_then_load_roundtrips_and_is_idempotent() {
        let root = temp_dir("rt");
        let dicts = root.join("opi").join("dicts");
        std::fs::create_dir_all(&dicts).unwrap();
        let mut logic = TsfLogic::with_dict(Box::new(engine_data::fallback_dict()));
        let mut last = None;
        let seeded = r#"{"version":1,"words":[{"text":"你好","freq":2}]}"#;
        logic.engine.import_user_words(seeded).unwrap();
        assert!(save_from(&logic, &dicts, &mut last).unwrap(), "首次写盘");
        assert!(
            !save_from(&logic, &dicts, &mut last).unwrap(),
            "内容未变不写"
        );
        let file = path_from_dicts_dir(&dicts);
        let json = std::fs::read_to_string(&file).unwrap();
        assert!(json.contains("你好"), "{json}");
        let mut restored = TsfLogic::with_dict(Box::new(engine_data::fallback_dict()));
        let n = load_into(&mut restored, &dicts).unwrap();
        assert_eq!(n, 1);
        assert!(restored.engine.export_user_words().contains("你好"));
        let _ = std::fs::remove_dir_all(&root);
    }
}
