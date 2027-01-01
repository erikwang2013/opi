// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! `dict_path` 的路径解析 + 回退语义测试。本机（Linux）可真跑：被测代码平台中立，
//! 全部输入由参数给（唯一读环境的 `env_dict_path` 用 `ENV_LOCK` 串行）。

use super::*;
use engine_core::dictionary::Dictionary;
use engine_data::format::{OpDict, RawEntry, serialize};
use std::fs;
use std::sync::Mutex;
use std::sync::atomic::{AtomicU64, Ordering};

/// 环境变量互斥：`set_var`/`remove_var` 是全局副作用，串行防并行测试竞争
/// （对照 fcitx5-opi `data_dir.rs` 的同名锁）。
static ENV_LOCK: Mutex<()> = Mutex::new(());

/// 唯一临时目录，`Drop` 时清理（失败路径也不残留）。
struct TempDir(PathBuf);

impl TempDir {
    fn new(tag: &str) -> Self {
        static COUNTER: AtomicU64 = AtomicU64::new(0);
        let dir = std::env::temp_dir().join(format!(
            "opi-tsf-dict-{tag}-{}-{}",
            std::process::id(),
            COUNTER.fetch_add(1, Ordering::Relaxed)
        ));
        let _ = fs::remove_dir_all(&dir); // 清理上次遗留
        fs::create_dir_all(&dir).expect("建临时目录");
        TempDir(dir)
    }

    fn path(&self) -> &Path {
        &self.0
    }
}

impl Drop for TempDir {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}

/// 合法词库字节：`ceshi → 测试`。该词**不在**内置 35 词里（`data/raw/fallback.tsv`），
/// 故 `query("ceshi")` 命中即证明装的是真词库、不是回退。
fn real_dict_bytes() -> Vec<u8> {
    serialize(&OpDict {
        entries: vec![RawEntry {
            pinyin: "ceshi".into(),
            word: "测试".into(),
            freq: 5000,
        }],
        pinyin_total: 5,
    })
}

/// 真词库文件写进 `dir`，返回路径。
fn write_dict(dir: &Path) -> PathBuf {
    let p = dir.join(DICT_FILE_NAME);
    fs::write(&p, real_dict_bytes()).expect("写词库");
    p
}

/// 头对、体坏（校验和不匹配）→ 走 `LoadError::Format`，即"损坏"而非"不存在"。
fn corrupt_dict_bytes() -> Vec<u8> {
    let mut b = real_dict_bytes();
    b[20] ^= 0xFF; // 与 engine-data loader.rs 的 corrupt_file_rejected 同一手法
    b
}

/// 断言装的是真词库（内容可查），兜底走 `Dictionary` 而不是只看长度。
fn assert_real_dict(load: &DictLoad) {
    let hits = load.dict.query("ceshi", 8);
    assert_eq!(
        hits.first().map(|e| e.word.as_str()),
        Some("测试"),
        "装上的应是真词库内容"
    );
}

// ---------- candidates：纯函数 ----------

#[test]
fn candidates_priority_is_env_then_dll_then_local_app_data() {
    let dll = Path::new("/dll/dir");
    let got: Vec<(PathBuf, Origin)> = candidates(
        Some(OsStr::new("/env/luna.opid")),
        Some(dll),
        Some(OsStr::new("/lad")),
    )
    .into_iter()
    .map(|c| (c.path, c.origin))
    .collect();
    assert_eq!(
        got,
        vec![
            (PathBuf::from("/env/luna.opid"), Origin::Env),
            (dll.join(DICT_FILE_NAME), Origin::DllDir),
            (
                PathBuf::from("/lad").join("opi").join(DICT_FILE_NAME),
                Origin::LocalAppData
            ),
        ]
    );
}

#[test]
fn candidates_env_is_taken_verbatim_not_as_a_dir() {
    // 环境变量给的是**文件全路径**：不追加 DICT_FILE_NAME（给它一个别的名字也照用，
    // 排障时才能指向任意构建产物）。
    let c = candidates(Some(OsStr::new("/tmp/whatever.opid")), None, None);
    assert_eq!(c.len(), 1);
    assert_eq!(c[0].path, PathBuf::from("/tmp/whatever.opid"));
}

#[test]
fn candidates_empty_env_equals_unset() {
    // 空串等同未设置（XDG 轨惯例；环境变量被 `set VAR=` 清空是常见操作）
    let c = candidates(Some(OsStr::new("")), Some(Path::new("/dll")), None);
    assert_eq!(c.len(), 1);
    assert_eq!(c[0].origin, Origin::DllDir);
}

#[test]
fn candidates_drop_absent_inputs_and_empty_all() {
    let c = candidates(None, None, Some(OsStr::new("/lad")));
    assert_eq!(c.len(), 1);
    assert_eq!(c[0].origin, Origin::LocalAppData);
    assert!(candidates(None, None, None).is_empty());
}

// ---------- env_dict_path：唯一读环境的一处 ----------

#[test]
fn env_dict_path_reads_env_empty_is_none() {
    let _g = ENV_LOCK.lock().unwrap();
    // Safety: edition 2024 起 set_var/remove_var 为 unsafe；ENV_LOCK 串行保护
    unsafe { std::env::remove_var(DICT_ENV_VAR) };
    assert_eq!(env_dict_path(), None, "未设置 → None");
    unsafe { std::env::set_var(DICT_ENV_VAR, "") };
    assert_eq!(env_dict_path(), None, "空串等同未设置");
    unsafe { std::env::set_var(DICT_ENV_VAR, "/tmp/x.opid") };
    assert_eq!(env_dict_path(), Some(OsString::from("/tmp/x.opid")));
    unsafe { std::env::remove_var(DICT_ENV_VAR) };
}

// ---------- load_dict：走候选 ----------

#[test]
fn env_candidate_wins_and_loads_real_dict() {
    let env_dir = TempDir::new("envwin");
    let dll_dir = TempDir::new("dllwin");
    let env = write_dict(env_dir.path());
    write_dict(dll_dir.path());
    let r = load_dict(Some(env.as_os_str()), Some(dll_dir.path()), None);
    assert_eq!(r.source.as_ref().map(|c| c.path.clone()), Some(env));
    assert_eq!(r.source.as_ref().map(|c| c.origin), Some(Origin::Env));
    assert!(r.notes.is_empty(), "成功装载不记流水账：{:?}", r.notes);
    assert_real_dict(&r);
}

#[test]
fn local_app_data_candidate_loads_when_others_absent() {
    let lad = TempDir::new("lad");
    // 词库在 `%LOCALAPPDATA%\opi\`（小写 opi 子目录），不是 LOCALAPPDATA 根下。
    let opi_dir = lad.path().join("opi");
    fs::create_dir(&opi_dir).expect("建 opi 子目录");
    let p = write_dict(&opi_dir);
    let r = load_dict(None, None, Some(lad.path().as_os_str()));
    assert_eq!(
        r.source.as_ref().map(|c| c.origin),
        Some(Origin::LocalAppData)
    );
    assert_eq!(r.source.as_ref().map(|c| c.path.clone()), Some(p));
    assert_real_dict(&r);
}

#[test]
fn missing_env_file_falls_through_to_dll_dir() {
    let env_dir = TempDir::new("envmiss");
    let dll_dir = TempDir::new("dllok");
    let missing = env_dir.path().join("not-there.opid");
    let dll = write_dict(dll_dir.path());
    let r = load_dict(Some(missing.as_os_str()), Some(dll_dir.path()), None);
    assert_eq!(r.source.as_ref().map(|c| c.path.clone()), Some(dll));
    assert_eq!(r.notes.len(), 1, "只该记缺失那一条：{:?}", r.notes);
    assert!(
        r.notes[0].contains("不存在"),
        "缺失要记成「不存在」：{:?}",
        r.notes
    );
    assert_real_dict(&r);
}

#[test]
fn corrupt_env_file_is_noted_and_falls_through() {
    // 损坏 ≠ 不存在：破坏的文件必须留下一条原因，且**不能**因此让用户没词库。
    let env_dir = TempDir::new("envbad");
    let dll_dir = TempDir::new("dllok2");
    let bad = env_dir.path().join(DICT_FILE_NAME);
    fs::write(&bad, corrupt_dict_bytes()).expect("写坏词库");
    let dll = write_dict(dll_dir.path());
    let r = load_dict(Some(bad.as_os_str()), Some(dll_dir.path()), None);
    assert_eq!(r.source.as_ref().map(|c| c.path.clone()), Some(dll));
    assert_eq!(r.notes.len(), 1, "坏的候选要留一条：{:?}", r.notes);
    let note = &r.notes[0];
    assert!(note.contains("不可用"), "坏要记成「不可用」：{note}");
    assert!(note.contains(DICT_FILE_NAME), "原因里要带路径：{note}");
    assert!(!note.contains("不存在"), "坏不是「不存在」：{note}");
    assert_real_dict(&r);
}

#[test]
fn existing_directory_as_candidate_is_not_found_but_noted() {
    // 存在但是个目录（或不可读）→ 不是「不存在」那条静默路径，要留原因再往下走。
    let env_dir = TempDir::new("envdir");
    let dll_dir = TempDir::new("dllok3");
    let dir_as_env = env_dir.path().join("a-directory.opid");
    fs::create_dir(&dir_as_env).expect("建目录");
    let dll = write_dict(dll_dir.path());
    let r = load_dict(Some(dir_as_env.as_os_str()), Some(dll_dir.path()), None);
    assert_eq!(r.source.as_ref().map(|c| c.path.clone()), Some(dll));
    assert_eq!(r.notes.len(), 1, "{:?}", r.notes);
    assert!(r.notes[0].contains("不可用"), "{:?}", r.notes);
}

#[test]
fn all_candidates_fail_uses_builtin_and_notes_each() {
    let lad = TempDir::new("ladempty"); // 目录存在但里面没有词库
    let n = load_dict(
        None,
        Some(Path::new("/nonexistent/dll")),
        Some(lad.path().as_os_str()),
    );
    assert!(n.source.is_none(), "全败 → 回退");
    assert_eq!(n.notes.len(), 2, "每个候选各一条：{:?}", n.notes);
    // 回退的是内置 35 词（与 engine-data 的 fallback 同一份），不是空引擎。
    assert_eq!(n.dict.len(), engine_data::fallback_dict().len());
    assert!(!n.dict.is_empty() && n.dict.query("ceshi", 8).is_empty());
}

#[test]
fn corrupt_single_candidate_falls_back_to_builtin() {
    // 最坏情况：唯一候选是坏的 —— 回退（不 panic、不空引擎），且原因留证。
    let dir = TempDir::new("onlybad");
    let bad = dir.path().join(DICT_FILE_NAME);
    fs::write(&bad, corrupt_dict_bytes()).expect("写坏词库");
    let r = load_dict(Some(bad.as_os_str()), None, None);
    assert!(r.source.is_none());
    assert_eq!(r.dict.len(), engine_data::fallback_dict().len());
    assert!(r.notes[0].contains("不可用"), "{:?}", r.notes);
}

// ---------- log_line：唯一一处日志格式（放本机测，Windows 侧只有 eprintln） ----------

#[test]
fn log_line_names_source_and_path() {
    let dir = TempDir::new("logok");
    let p = write_dict(dir.path());
    let r = load_dict(Some(p.as_os_str()), None, None);
    let line = r.log_line();
    assert!(line.contains(&p.display().to_string()), "{line}");
    assert!(line.contains(DICT_ENV_VAR), "来源要写进日志：{line}");
    assert!(line.contains("词库"), "{line}");
}

#[test]
fn log_line_names_fallback_with_reasons() {
    let r = load_dict(None, Some(Path::new("/nonexistent/dll")), None);
    let line = r.log_line();
    assert!(line.contains("回退"), "{line}");
    assert!(line.contains("不存在"), "原因要写进日志：{line}");
    assert!(line.contains(DICT_FILE_NAME), "{line}");
}

// ---------- 导入词库目录（M3 2c，2026-10-14）：目录推导 + 列表 ----------
// 契约镜像：`Dicts.kt` 的 dictsDirFor/listDicts、`cpp/opi_dicts.h` 的 opiDictsDir/
// opiDictsImportAll。三处**任何一处**错 = 设置窗导入的词库 IME 永远读不到（静默）。

#[test]
fn dicts_dir_is_localappdata_opi_dicts() {
    // 与 desktop Dicts.kt 的 Windows 分支逐字对应，也与 settings::path_in 同一形状。
    assert_eq!(
        dicts_dir(Some(OsStr::new("C:\\Users\\u\\AppData\\Local"))),
        PathBuf::from("C:\\Users\\u\\AppData\\Local")
            .join("opi")
            .join("dicts")
    );
    // 缺/空环境变量：不 panic，退化成相对路径（扫不到 = 零导入词库）。
    assert_eq!(dicts_dir(None), PathBuf::from("opi/dicts"));
    assert_eq!(dicts_dir(Some(OsStr::new(""))), PathBuf::from("opi/dicts"));
}

#[test]
fn list_dicts_takes_only_tsv_regular_files_sorted() {
    let dir = TempDir::new("listdicts");
    fs::write(dir.path().join("b.tsv"), "词\tci\t1\n").expect("写");
    fs::write(dir.path().join("a.tsv"), "词\tci\t1\n").expect("写");
    fs::write(dir.path().join("notes.txt"), "不是词库\n").expect("写");
    fs::write(dir.path().join(".tsv"), "词干是空的\n").expect("写"); // 名字就是 .tsv：不列
    fs::create_dir_all(dir.path().join("sub.tsv")).expect("建目录");

    let listed = list_dicts(dir.path());
    let names: Vec<&str> = listed.iter().map(|(n, _)| n.as_str()).collect();
    assert_eq!(names, vec!["a", "b"], "只收 *.tsv 的普通文件，按名字排序");
    // 名字 = 文件名去 `.tsv`（停用名单里写的就是这个名字）；路径就是目录里那个文件。
    assert_eq!(listed[0].1.file_name().unwrap(), OsStr::new("a.tsv"));

    // 目录不在：空表（**不是错误** —— 还没导入过是常态）。
    assert!(list_dicts(&dir.path().join("nope")).is_empty());
}

// ---------- trad：候选与可选装载 ----------

#[test]
fn trad_candidates_use_env_sibling_then_dll_then_local_app_data() {
    let got: Vec<(PathBuf, Origin)> = trad_candidates(
        Some(OsStr::new("/env/luna.opid")),
        Some(Path::new("/dll/dir")),
        Some(OsStr::new("/lad")),
    )
    .into_iter()
    .map(|c| (c.path, c.origin))
    .collect();
    assert_eq!(
        got,
        vec![
            (PathBuf::from("/env/trad.opid"), Origin::Env),
            (PathBuf::from("/dll/dir/trad.opid"), Origin::DllDir),
            (PathBuf::from("/lad/opi/trad.opid"), Origin::LocalAppData),
        ]
    );
    // 空 env 等同未设置（与 candidates 同一条）。
    assert!(trad_candidates(Some(OsStr::new("")), None, None).is_empty());
}

#[test]
fn load_trad_absent_is_none_not_fallback() {
    let dir = TempDir::new("trad-absent");
    let load = load_trad(None, Some(dir.path()), None);
    assert!(load.dict.is_none(), "trad 缺失不应回落内置词库");
    assert!(load.source.is_none());
    assert!(
        load.log_line().contains("回退主库"),
        "日志应说明回退语义：{}",
        load.log_line()
    );
}

#[test]
fn load_trad_loads_real_dict() {
    let dir = TempDir::new("trad-load");
    let path = dir.path().join(TRAD_FILE_NAME);
    fs::write(&path, real_dict_bytes()).expect("写繁体词库");
    let load = load_trad(None, Some(dir.path()), None);
    let dict = load.dict.as_ref().expect("应装上繁体词库");
    assert_eq!(
        dict.query("ceshi", 8).first().map(|e| e.word.as_str()),
        Some("测试")
    );
    assert_eq!(
        load.source.as_ref().map(|c| c.path.as_path()),
        Some(path.as_path())
    );
    assert!(load.log_line().contains("繁体词库"), "{}", load.log_line());
}

#[test]
fn load_trad_corrupt_first_candidate_falls_through() {
    let env_dir = TempDir::new("trad-env-bad");
    let dll_dir = TempDir::new("trad-dll-good");
    fs::write(env_dir.path().join(TRAD_FILE_NAME), corrupt_dict_bytes()).expect("写坏词库");
    fs::write(dll_dir.path().join(TRAD_FILE_NAME), real_dict_bytes()).expect("写真词库");
    let env = env_dir.path().join(DICT_FILE_NAME);
    let load = load_trad(Some(env.as_os_str()), Some(dll_dir.path()), None);
    assert!(load.dict.is_some(), "坏的首候选应继续尝试下一候选");
    assert_eq!(load.source.expect("应记录胜出候选").origin, Origin::DllDir);
    assert!(
        load.notes.iter().any(|n| n.contains("不可用")),
        "坏候选必须留证：{:?}",
        load.notes
    );
}

#[test]
fn load_trad_corrupt_only_is_none() {
    let dir = TempDir::new("trad-corrupt");
    fs::write(dir.path().join(TRAD_FILE_NAME), corrupt_dict_bytes()).expect("写坏词库");
    let load = load_trad(None, Some(dir.path()), None);
    assert!(load.dict.is_none(), "唯一的 trad 坏了 → None，不装半份");
    assert!(
        load.notes.iter().any(|n| n.contains("不可用")),
        "{:?}",
        load.notes
    );
}

#[test]
fn user_data_root_is_localappdata_and_keeps_install_legacy_roots() {
    use super::{resolve_data_root, resolve_data_roots, user_data_dir_name};
    use std::ffi::OsStr;
    let identity = OsStr::new("C:\\Users\\u");
    assert_eq!(user_data_dir_name(Some(identity)), "u-95934ac1477e4bb9");
    assert_eq!(user_data_dir_name(None), "u-e3b0c44298fc1c14");
    let root = TempDir::new("install-data-root");
    let app = root.path().join("app");
    let data = root.path().join("data");
    fs::create_dir_all(&app).unwrap();
    fs::create_dir_all(&data).unwrap();
    let (got, legacy_user, base) = resolve_data_roots(
        Some(OsStr::new("C:/Users/u/AppData/Local")),
        Some(&app),
        Some(identity),
    );
    assert_eq!(
        got,
        PathBuf::from("C:/Users/u/AppData/Local").join("opi"),
        "写入位置始终是用户私有的 %LOCALAPPDATA%\\opi，不优先安装目录 data"
    );
    assert_eq!(
        legacy_user,
        Some(data.join("u-95934ac1477e4bb9")),
        "v1.31.25 的 u-<hash> 仅作只读回退"
    );
    assert_eq!(base, Some(data.clone()));
    let got_only = resolve_data_root(
        Some(OsStr::new("C:/Users/u/AppData/Local")),
        Some(&app),
        Some(identity),
    );
    assert_eq!(got_only, got);
    let root2 = TempDir::new("install-data-root-missing");
    let missing_app = root2.path().join("app");
    fs::create_dir_all(&missing_app).unwrap();
    let legacy = resolve_data_root(
        Some(OsStr::new("C:/Users/u/AppData/Local")),
        Some(&missing_app),
        Some(identity),
    );
    let _ = fs::remove_dir_all(root2.path());
    assert_eq!(
        legacy,
        PathBuf::from("C:/Users/u/AppData/Local").join("opi")
    );
    let _ = fs::remove_dir_all(root.path());
}

#[test]
fn user_data_root_falls_back_to_dicts_parent_without_remembered_root() {
    use super::{data_root_from_dicts, legacy_data_root_from_dicts};
    let dicts = Path::new("/tmp/opi/dicts");
    assert_eq!(data_root_from_dicts(dicts), Path::new("/tmp/opi"));
    assert_eq!(legacy_data_root_from_dicts(dicts), Path::new("/tmp/opi"));
}
