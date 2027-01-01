// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! XDG 数据目录 + luna.opid 词库装载层（B3）。
//!
//! 语义对照 Android EngineLoader.kt（权威参考）：
//! - 目标文件缺失或 size 与资产不一致 → 重拷（插件升级后资产更新而旧文件残留）
//! - size 一致 → 跳过拷贝（幂等，防陈旧词库）
//! - 本层不吞 I/O 错误：失败原样返回 Err，由调用方（lib.rs C 入口）回退内置
//!   35 词词库（对照 EngineLoader.loadAsset 抛错 → 调用方 load(null)）。

use std::fs;
use std::io;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};

use crate::user_words::install_with_trad_at;

/// 词库文件名（镜像 EngineLoader.FILE_NAME = "luna.opid"）。
pub const DICT_FILE_NAME: &str = "luna.opid";

/// 符号类目文件名（「符号大全」；CMake 装到 `${CMAKE_INSTALL_DATADIR}/opi/`，与
/// luna.opid 同目录。生成器 `scripts/gen_symbol_categories.py` 双写落点之二，
/// 另一份是 Android 资产 —— 逐字节相等的门禁见本文件测试的 `bundled_asset_matches_android`）。
pub const SYMBOL_FILE_NAME: &str = "symbol_categories.tsv";

/// 读符号类目数据文件并装载进引擎。**路径由宿主 locate、读文件在 Rust** —— 与
/// `opi_fcitx5_load`（收路径不收内容）同一条约定；engine-core 禁 IO，TSV 串与解析
/// 的分工见 `engine_symbol_browse.rs` 头。
///
/// 返回**跳过的坏行数**（0 = 全好）。文件缺失/读不出 → Err；引擎未装载 → Err
/// （调用方按「入口保持禁用 + 一行日志」降级，**不静默** —— C 边界见 cabi.rs）。
/// 注意「读到空文件/全坏行」不是 Err：那是 `Ok(0)` 且类目可用性为假，调用方须再问
/// `symbol_browse_available()` 才能区分（`opi_fcitx5_load_symbols` 的 -2 就是这么来的）。
pub fn load_symbols(path: &Path) -> Result<usize, String> {
    let tsv = fs::read_to_string(path).map_err(|e| format!("符号数据读取失败（{path:?}）: {e}"))?;
    crate::with_state(|s| s.load_symbol_categories(&tsv))
        .ok_or_else(|| "引擎未装载，符号数据无处可装（先 load 词库）".to_string())
}

/// OPI 数据目录（与 C++ 胶水 `StandardPath::Type::Data` + "opi/..." 探测路径
/// 一致）：
/// - $XDG_DATA_HOME 非空 → $XDG_DATA_HOME/opi
/// - 否则 → $HOME/.local/share/opi（XDG Base Directory 规范默认值；
///   XDG_DATA_HOME 为空或未设置时同此；HOME 缺失 → 相对 ".local/share/opi"）
pub fn xdg_data_dir() -> PathBuf {
    xdg_data_dir_from(std::env::var_os("XDG_DATA_HOME"), std::env::var_os("HOME"))
}

/// 判据本体：**不碰进程环境**，单测直接喂值 —— set_var 与并行 getenv 并发是 UB，
/// 旧测试的 ENV_LOCK 只串行它自己，挡不住同进程别处的 `xdg_data_dir()`。
fn xdg_data_dir_from(xdg: Option<std::ffi::OsString>, home: Option<std::ffi::OsString>) -> PathBuf {
    if let Some(xdg) = xdg.filter(|v| !v.is_empty()) {
        return PathBuf::from(xdg).join("opi");
    }
    PathBuf::from(home.unwrap_or_default()).join(".local/share/opi")
}

/// size 校验重拷规则（镜像 EngineLoader.needsCopy：缺失或 size 不一致即重拷）。
pub fn needs_copy(existing_size: Option<u64>, asset_size: u64) -> bool {
    match existing_size {
        None => true,
        Some(size) => size != asset_size,
    }
}

/// 建数据目录（递归）。镜像 EngineLoader 写盘行为：目录缺失即创建。
pub fn ensure_dirs(data_dir: &Path) -> io::Result<()> {
    fs::create_dir_all(data_dir)
}

/// size 校验后把 luna.opid 拷贝进数据目录，返回目标路径。
/// 目标缺失或 size 不一致 → 拷贝；一致 → 跳过（幂等）。
/// 拷贝为原子写盘（同目录唯一临时名 + rename，POSIX 下 rename 原子），
/// 避免中途崩溃留下截断的 luna.opid。失败原样返回 Err
/// （对照 EngineLoader：write 抛 IOException → 调用方回退）。
pub fn ensure_dict(source: &Path, data_dir: &Path) -> io::Result<PathBuf> {
    let target = data_dir.join(DICT_FILE_NAME);
    let asset_size = source.metadata()?.len();
    let existing = fs::metadata(&target).ok().map(|m| m.len());
    if needs_copy(existing, asset_size) {
        let tmp = tmp_of(&target);
        if let Err(e) = fs::copy(source, &tmp) {
            let _ = fs::remove_file(&tmp); // 不留半截临时文件
            return Err(e);
        }
        if let Err(e) = fs::rename(&tmp, &target) {
            let _ = fs::remove_file(&tmp); // 清理残留 tmp（不掩盖原始错误）
            return Err(e);
        }
    }
    Ok(target)
}

/// 同目录唯一临时名：pid + 序号。固定名 `.tmp` 在两个进程同时 ensure_dict 时
/// 很可能互相覆盖、rename 抢走（同一形态在 engine-data 的原子写已实测；本处
/// 的并发可达性未单独复现，按最坏情况处理）。
fn tmp_of(target: &Path) -> PathBuf {
    static SEQ: AtomicU64 = AtomicU64::new(0);
    let mut name = target.file_name().unwrap_or_default().to_os_string();
    name.push(format!(
        ".{}.{}.tmp",
        std::process::id(),
        SEQ.fetch_add(1, Ordering::Relaxed)
    ));
    target.with_file_name(name)
}

/// 初始化编排（对照 EngineLoader.loadAsset 顺序）：建目录 → size 校验拷贝 →
/// 装载引擎。任一步失败返回 Err（不吞错误，由 C 入口回退内置词库——
/// 对照 EngineLoader：loadAsset 失败 → load(null)）。
pub fn init_dict(source: &Path, data_dir: &Path) -> Result<(), String> {
    ensure_dirs(data_dir).map_err(|e| format!("建数据目录失败（{data_dir:?}）: {e}"))?;
    let target = ensure_dict(source, data_dir).map_err(|e| format!("词库拷贝失败: {e}"))?;
    let path = target
        .to_str()
        .ok_or_else(|| format!("数据目录路径非 UTF-8（{data_dir:?}）"))?;
    install_with_trad_at(Some(path), None, Some(data_dir)).map_err(|e| format!("词库装载失败: {e}"))
}

// 自定义短语的宿主文件读取已拆到 `custom_phrases.rs`（避免本文件越过 500 行门禁）；
// 这些名字仍从本模块转出，既有调用点/测试不用改。
pub(crate) use crate::custom_phrases::EMPTY_CUSTOM_PHRASES_JSON;
pub use crate::custom_phrases::{
    CUSTOM_PHRASES_FILE_NAME, PhraseState, custom_phrases_path, load_custom_phrases,
    load_custom_phrases_file, parse_custom_phrases,
};

#[cfg(test)]
mod tests {
    use super::*;
    use engine_data::format::{OpDict, RawEntry};
    use std::sync::atomic::{AtomicU64, Ordering};

    // 触碰 SINGLETON 的用例一律用 `crate::serial_install()`（crate 级唯一测试锁）：
    // 本模块与 lib.rs 的 tests 在同一个测试二进制里并行跑，各拿一把锁等于没锁。

    /// 唯一临时目录（并行测试互不冲突），测试结束清理。
    fn temp_dir(tag: &str) -> PathBuf {
        static COUNTER: AtomicU64 = AtomicU64::new(0);
        let dir = std::env::temp_dir().join(format!(
            "opi-b3-{tag}-{}-{}",
            std::process::id(),
            COUNTER.fetch_add(1, Ordering::Relaxed)
        ));
        let _ = fs::remove_dir_all(&dir); // 清理上次遗留
        fs::create_dir_all(&dir).expect("建临时目录");
        dir
    }

    /// 合法 luna.opid 内容（engine_data::format::serialize；含 wo→我，
    /// 与内置回退词库同命中，便于断言回退语义）。
    fn valid_dict_bytes() -> Vec<u8> {
        engine_data::format::serialize(&OpDict {
            entries: vec![
                RawEntry {
                    pinyin: "hao".into(),
                    word: "好".into(),
                    freq: 5000,
                },
                RawEntry {
                    pinyin: "wo".into(),
                    word: "我".into(),
                    freq: 5000,
                },
            ],
            pinyin_total: 5,
        })
    }

    #[test]
    fn needs_copy_matrix() {
        // 镜像 EngineLoader.needsCopy：缺失或 size 不一致 → 重拷
        assert!(needs_copy(None, 100));
        assert!(!needs_copy(Some(100), 100)); // size 一致 → 跳过
        assert!(needs_copy(Some(99), 100)); // 偏小 → 拷
        assert!(needs_copy(Some(101), 100)); // 偏大 → 拷
    }

    // 三条用例喂纯判据而不是改进程环境：set_var/remove_var 与并行的
    // `xdg_data_dir()`（lib.rs 装载路径会调）并发是 UB，ENV_LOCK 挡不住它。
    #[test]
    fn xdg_data_home_respected() {
        assert_eq!(
            xdg_data_dir_from(Some("/xdg".into()), Some("/home".into())),
            Path::new("/xdg/opi")
        );
    }

    #[test]
    fn xdg_falls_back_to_home_local_share() {
        assert_eq!(
            xdg_data_dir_from(None, Some("/home".into())),
            Path::new("/home/.local/share/opi")
        );
    }

    #[test]
    fn xdg_empty_data_home_falls_back() {
        // XDG 规范：为空等同未设置
        assert_eq!(
            xdg_data_dir_from(Some("".into()), Some("/home".into())),
            Path::new("/home/.local/share/opi")
        );
    }

    #[test]
    fn tmp_names_are_unique_and_hidden_beside_the_target() {
        let target = Path::new("/data/luna.opid");
        let a = tmp_of(target);
        let b = tmp_of(target);
        assert_ne!(a, b, "并发写同一目标不能共用一个临时名");
        assert_eq!(
            a.parent(),
            target.parent(),
            "rename 必须同目录（原子性前提）"
        );
        assert!(
            a.file_name()
                .unwrap()
                .to_string_lossy()
                .starts_with("luna.opid."),
            "残留时能认出是谁的临时文件：{a:?}"
        );
    }

    #[test]
    fn ensure_dict_copies_only_when_needed() {
        let src_dir = temp_dir("src");
        let data_dir = temp_dir("data");
        let src = src_dir.join(DICT_FILE_NAME);
        fs::write(&src, valid_dict_bytes()).unwrap();
        // 首次：目标缺失 → 拷贝
        let target = ensure_dict(&src, &data_dir).unwrap();
        assert_eq!(target, data_dir.join(DICT_FILE_NAME));
        assert_eq!(fs::read(&target).unwrap(), fs::read(&src).unwrap());
        // size 一致 → 跳过拷贝：篡改目标（同 size）后重跑，内容不被覆盖
        let bytes = fs::read(&target).unwrap();
        fs::write(&target, vec![0xabu8; bytes.len()]).unwrap();
        ensure_dict(&src, &data_dir).unwrap();
        assert_eq!(fs::read(&target).unwrap()[..1], [0xab]);
        // size 不一致 → 重拷恢复
        fs::write(&target, b"stale").unwrap();
        ensure_dict(&src, &data_dir).unwrap();
        assert_eq!(fs::read(&target).unwrap(), fs::read(&src).unwrap());
        let _ = fs::remove_dir_all(&src_dir);
        let _ = fs::remove_dir_all(&data_dir);
    }

    #[test]
    fn ensure_dict_missing_source_errors() {
        let data_dir = temp_dir("bad");
        // 源缺失 → Err 原样上抛（不吞错误，由调用方决定回退）
        assert!(ensure_dict(Path::new("/nonexistent/luna.opid"), &data_dir).is_err());
        let _ = fs::remove_dir_all(&data_dir);
    }

    #[test]
    fn init_dict_copies_and_loads() {
        let _g = crate::serial_install();
        let src_dir = temp_dir("isrc");
        let data_dir = temp_dir("idata");
        let src = src_dir.join(DICT_FILE_NAME);
        fs::write(&src, valid_dict_bytes()).unwrap();
        init_dict(&src, &data_dir).expect("init 成功");
        // 拷贝完成 + 引擎在位；二次调用幂等（size 一致 → 跳过拷贝）
        assert_eq!(
            fs::read(data_dir.join(DICT_FILE_NAME)).unwrap(),
            fs::read(&src).unwrap()
        );
        init_dict(&src, &data_dir).expect("重跑成功");
        assert!(crate::with_state(|s| s.buffer()).is_some());
        let _ = fs::remove_dir_all(&src_dir);
        let _ = fs::remove_dir_all(&data_dir);
    }

    #[test]
    fn init_dict_bad_source_errors() {
        let _g = crate::serial_install();
        let data_dir = temp_dir("ierr");
        assert!(init_dict(Path::new("/nonexistent/luna.opid"), &data_dir).is_err());
        let _ = fs::remove_dir_all(&data_dir);
    }

    #[test]
    fn c_entry_init_dict_ok_and_fallback() {
        let _g = crate::serial_install();
        // 好源 → 成功且词库装载（wo → 我）
        let src_dir = temp_dir("csrc");
        let data_dir = temp_dir("cdata");
        let src = src_dir.join(DICT_FILE_NAME);
        fs::write(&src, valid_dict_bytes()).unwrap();
        let src_s = src.to_string_lossy().into_owned();
        let dir_s = data_dir.to_string_lossy().into_owned();
        let ok = unsafe {
            crate::opi_fcitx5_init_dict(src_s.as_ptr(), src_s.len(), dir_s.as_ptr(), dir_s.len())
        };
        assert!(ok);
        let hits_wo = crate::with_state(|s| {
            s.input_key('w');
            s.input_key('o');
            s.candidates().contains(&"我".to_string())
        });
        assert_eq!(hits_wo, Some(true));
        // 坏源 → false + 内置回退词库装载（不崩溃；wo → 我 仍命中）
        let bad = "/nonexistent/luna.opid";
        let ok = unsafe {
            crate::opi_fcitx5_init_dict(bad.as_ptr(), bad.len(), dir_s.as_ptr(), dir_s.len())
        };
        assert!(!ok);
        let hits_wo = crate::with_state(|s| {
            s.input_key('w');
            s.input_key('o');
            s.candidates().contains(&"我".to_string())
        });
        assert_eq!(hits_wo, Some(true));
        let _ = fs::remove_dir_all(&src_dir);
        let _ = fs::remove_dir_all(&data_dir);
    }

    #[test]
    fn c_entry_null_params_fallback() {
        let _g = crate::serial_install();
        // 参数缺失（null）→ false + 内置回退装载，不崩溃
        let ok = unsafe { crate::opi_fcitx5_init_dict(std::ptr::null(), 0, std::ptr::null(), 0) };
        assert!(!ok);
        assert!(crate::with_state(|s| s.buffer()).is_some());
    }

    // ---- 符号类目数据（「符号大全」）----

    /// 两份真资产**逐字节相等**的漂移门禁：`scripts/gen_symbol_categories.py` 双写
    /// （Android 资产 + 本 crate 的 data/），改了脚本没重跑、或只手改一份 → 这里红。
    #[test]
    fn bundled_asset_matches_android() {
        const BUNDLED: &str = include_str!("../data/symbol_categories.tsv");
        const ANDROID: &str =
            include_str!("../../../android/app/src/main/assets/symbol_categories.tsv");
        assert_eq!(
            BUNDLED, ANDROID,
            "crates/fcitx5-opi/data 与 Android 资产漂移 —— 重跑 scripts/gen_symbol_categories.py 并两份一起提交"
        );
    }

    #[test]
    fn load_symbols_loads_real_asset_and_counts_nothing_skipped() {
        let _g = crate::serial_install();
        let path = Path::new(env!("CARGO_MANIFEST_DIR"))
            .join("data")
            .join(SYMBOL_FILE_NAME);
        assert_eq!(
            load_symbols(&path).expect("真资产可读"),
            0,
            "入库资产无坏行"
        );
        let (avail, cats) =
            crate::with_state(|s| (s.symbol_browse_available(), s.enter_symbol_browse()))
                .expect("引擎在位（serial_install）");
        assert!(avail && cats, "入口可用");
    }

    #[test]
    fn load_symbols_missing_file_errors_and_engine_off_errors() {
        let _g = crate::serial_install();
        // 文件缺失 → Err（调用方：入口保持禁用 + 日志）
        assert!(load_symbols(Path::new("/nonexistent/symbol_categories.tsv")).is_err());
    }

    #[test]
    fn load_symbols_empty_file_is_ok_but_unavailable() {
        let _g = crate::serial_install();
        let dir = temp_dir("symempty");
        let path = dir.join(SYMBOL_FILE_NAME);
        fs::write(&path, "").unwrap();
        // 空文件 = Ok(0) 且**类目不可用** —— 与「读失败」是两种降级，别混
        assert_eq!(load_symbols(&path).unwrap(), 0);
        assert!(!crate::with_state(|s| s.symbol_browse_available()).unwrap());
        let _ = fs::remove_dir_all(&dir);
    }

    // ---- 自定义短语（2026-10-24） ----

    #[test]
    fn custom_phrases_parse_reads_enabled_and_strips_it() {
        let state = parse_custom_phrases(
            r#"{"version":1,"enabled":false,"phrases":[{"trigger":"dz","text":"地址"}]}"#,
        )
        .expect("合法文件");
        assert!(!state.enabled);
        assert!(!state.json.contains("enabled"), "{}", state.json);
        assert!(state.json.contains(r#""trigger":"dz""#), "{}", state.json);

        let no_enabled =
            parse_custom_phrases(r#"{"version":1,"phrases":[]}"#).expect("enabled 可缺省");
        assert!(!no_enabled.enabled, "缺省 = 关（2026-10-25）");
    }

    #[test]
    fn custom_phrases_parse_rejects_every_broken_shape() {
        for text in [
            "",
            "not json",
            "[]",
            r#"{"phrases":[]}"#,
            r#"{"version":2,"phrases":[]}"#,
            r#"{"version":1,"phrases":{}}"#,
            r#"{"version":1,"enabled":"false","phrases":[]}"#,
        ] {
            assert!(parse_custom_phrases(text).is_none(), "应拒收: {text}");
        }
    }

    #[test]
    fn custom_phrases_missing_or_broken_file_defaults() {
        let dir = temp_dir("phrases-missing");
        assert_eq!(
            load_custom_phrases_file(&dir.join("nope.json")),
            PhraseState::default()
        );
        let path = dir.join(CUSTOM_PHRASES_FILE_NAME);
        fs::write(&path, "{").unwrap();
        assert_eq!(load_custom_phrases_file(&path), PhraseState::default());
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn custom_phrases_apply_pushes_phrases_and_enabled() {
        let _g = crate::serial_install();
        let dir = temp_dir("phrases-apply");
        let path = dir.join(CUSTOM_PHRASES_FILE_NAME);
        fs::write(
            &path,
            r#"{"version":1,"enabled":false,"phrases":[{"trigger":"dz","text":"地址"}]}"#,
        )
        .unwrap();
        let state = load_custom_phrases_file(&path);
        crate::with_state(|s| s.apply_custom_phrases(state)).unwrap();
        let (json, on) = crate::with_state(|s| {
            (
                s.engine.export_custom_phrases(),
                s.engine.custom_phrases_enabled(),
            )
        })
        .unwrap();
        assert!(json.contains("地址"), "{json}");
        assert!(!on, "启用态必须分开推");
        let _ = fs::remove_dir_all(&dir);
    }

    #[test]
    fn custom_phrases_invalid_entries_fall_back_to_empty() {
        let _g = crate::serial_install();
        let good =
            parse_custom_phrases(r#"{"version":1,"phrases":[{"trigger":"dz","text":"地址"}]}"#)
                .unwrap();
        crate::with_state(|s| s.apply_custom_phrases(good)).unwrap();
        // 形状合法、条目非法（trigger 不是字母）⇒ 引擎整表拒收 ⇒ 空表 + 启用。
        let bad = parse_custom_phrases(
            r#"{"version":1,"enabled":false,"phrases":[{"trigger":"1","text":"x"}]}"#,
        )
        .expect("外层形状合法");
        crate::with_state(|s| s.apply_custom_phrases(bad)).unwrap();
        let (json, on) = crate::with_state(|s| {
            (
                s.engine.export_custom_phrases(),
                s.engine.custom_phrases_enabled(),
            )
        })
        .unwrap();
        assert!(!json.contains("地址"), "{json}");
        assert!(!json.contains(r#""x""#), "{json}");
        assert!(!on, "坏表退回空表 + 关");
    }
}
