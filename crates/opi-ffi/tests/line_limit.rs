// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! **500 行规矩的门禁** —— 此前这条规矩**零工具把守**：全仓 `wc -l` 只出现在
//! `crates/opi-ffi/tests/c_abi/run.sh`（那里数的是导出符号），CI / scripts / tests
//! 都没有行数检查 ⇒ 越线**没有任何工具会发现**，全靠人记得量。本会话手工量出过两次实锤
//! （`fcitx5-opi/src/lib.rs` 516、`tsf-opi/src/vk.rs` 520）。
//!
//! ## 口径（三条，都是踩过的形状）
//!
//! * **按文件系统遍历，不用 `git ls-files`**：本仓大量**未跟踪但真实存在**的源码
//!   （拆分产物：`crates/fcitx5-opi/cpp/opi_json.h`、`crates/tsf-opi/src/vk_tests.rs` …）。
//!   `git ls-files` 会**整个漏掉**它们，而它们正是最该被看住的那批。
//! * **行数 = 文件有多少行**，不是 `wc -l`（那数的是换行符）：**末尾没有换行符的最后一行照样计入**。
//!   差别正好落在 500 这一格上 —— 501 行且末行无换行符时 `wc -l` 报 500（**放过**），
//!   本门禁报 501（**红**）。所以这里不采用 `wc -l` 语义。
//! * 上限**写死 500**，不做成可配置的（明文规矩，不是参数）。
//!
//! ## 排除项（每条都得说得出理由）
//!
//! | 排除 | 理由 |
//! |---|---|
//! | `*.md` | 本仓明文「500 行只管**源码**」；`plans/` 里本来就有 2000+ 行的文档 |
//! | `.` 开头的目录 | 版本控制/工具目录（`.git` `.github` `.agents` `.claude-flow` `.gradle`） |
//! | `target/` `build/` `__pycache__/` `node_modules/` | 构建与缓存产物 |
//! | `dist/`（2026-10-25 加） | 本机发布打包产物（`.msi`/`.apk`/`.rpm` …）。旧版 RPM 是 88MB 的 **UTF-8 可解码**文件，扫它会每次发布后把门禁拖到分钟级；构建产物不是源码 |
//! | `site/download/`（2026-10-26 加） | 站点分发的安装包镜像（APK/PKG/IPA/HAP/EXE/deb/rpm，总量数百 MB）；与 `dist/` 同类，不是源码 |
//! | `data/generated/` `data/raw/` | 生成物与原始数据（`.tsv` 等） |
//! | `android/app/src/main/assets/`（2026-10-09 加） | **随包分发的数据资产**：词库 `.opid`（二进制，本就按内容跳过）与部首索引 `.tsv`（文本 —— 正是它暴露了这条口径缺口）。与 `data/raw/` 同类，不是源码 |
//! | `crates/fcitx5-opi/data/`（2026-10-16 加） | **随包分发的数据资产**（同 android assets 那条）：symbol_categories.tsv 与康熙词库 kangxi.tsv —— 后者 2 万行文本又暴露了同一缺口。数据不是源码 |
//! | `harmony/entry/src/main/resources/rawfile/`（2026-10-20 加） | **随包分发的数据资产**（同 android assets 那条）：symbol_categories.tsv 与 rare_index.tsv（10 万行）由 `scripts/prepare_harmony_dicts.sh` 拷入。数据不是源码 |
//! | `Cargo.lock`（按文件名） | cargo 生成并重写的锁文件（本仓 730 行），不是源码 —— 属于**按名字放行的两类**之一（另一类是下面的中间态） |
//! | `nix/gradle-artifacts.json`（按文件名，2027-01-02 加） | Nix 离线 Gradle 仓库的工件 URL + SHA-256 清单（306 项、1532 行，由干净构建导出），与 `Cargo.lock` 同类的依赖锁定数据，不是可拆的源码 |
//! | `*.tmp` / `*.tmp.*`（按文件名） | **原子写的中间态**：写完即 rename，正常只活毫秒级。本仓三处原子写用裸 `.tmp`（`engine-data/src/user_words.rs` 的 `TMP_SUFFIX`、`crates/fcitx5-opi/src/data_dir.rs:56`、`scripts/gen_*.py`），实测撞红的还有 `macos/README.md.tmp.<pid>.<rand>` 这一种。它**不是源码，是源码的中间态** —— 瞬时文件不该让门禁在并发树里周期性假红（那种红重跑就没有、不可复现，最容易被当成真回归查半天）。代价如实记：谁把一个超线的 `*.tmp` **永久**留在这儿，本门禁看不见 |
//! | 非 UTF-8 文件 | 二进制（`.opid` `.so` `.a` `.class` `.deb` `ruvector.db` …）—— 按**内容**判，不列扩展名 |
//!
//! ## 覆盖边界（本门禁**不**保证的）
//!
//! * **隐藏目录整个不扫**：`.github/workflows/*.yml` 之类不在内。它们不是源码，
//!   但**如实记**：若哪天 CI 配置里塞了长文件，本门禁看不见。
//! * **只数行数，不看内容**：500 行以内的文件里写了什么，本门禁一句话都不说
//!   （压缩成一行的一万字符文件它也照绿）。
//! * **生成物不在内**：某个手工源文件若被生成器改写成超线，它会被抓到；但生成器
//!   **自己**的产物目录已被排除。
//! * 它是**文本扫描**，判据只是「行数」与「能不能 UTF-8 解码」，与 `cfg`、宏、门禁无关。

use std::path::{Path, PathBuf};

/// 明文规矩，写死。
const LIMIT: usize = 500;

/// 目录级排除：`.` 开头的一律不看（VCS/工具/缓存），其余按名。
fn dir_is_excluded(name: &str) -> bool {
    name.starts_with('.') || matches!(name, "target" | "build" | "__pycache__" | "node_modules")
}

/// 路径级排除：生成物与原始数据（按**路径前缀**，不是按目录名 ——
/// `crates/fcitx5-opi/data/` 是词的库数据，不在排除之列）。
fn path_is_excluded(rel: &str) -> bool {
    rel.starts_with("dist/")
        || rel.starts_with("site/download/")
        || rel.starts_with("data/generated/")
        || rel.starts_with("data/raw/")
        // 随包分发的**数据资产**（词库 .opid、部首索引 .tsv，同 [data/raw] 一类）。
        // 此前没撞上是运气：.opid 是二进制、按内容就被跳过了；2026-10-09 加的
        // rare_index.tsv 是**文本**资产才把这条缺口暴露出来。数据不是源码。
        || rel.starts_with("android/app/src/main/assets/")
        // 随包分发的**数据资产**（2026-10-16 加，同 android assets 一条的理由）：
        // 康熙词库 kangxi.tsv（2 万行）住在 fcitx5 的部署副本目录里。数据不是源码。
        || rel.starts_with("crates/fcitx5-opi/data/")
        // 随包分发的数据资产（2026-10-20 加，同上一条）：鸿蒙 rawfile 里的
        // symbol_categories.tsv / rare_index.tsv 由 prepare 脚本拷入，数据不是源码。
        || rel.starts_with("harmony/entry/src/main/resources/rawfile/")
        // 设置/关于页的翻译数据（2026-11-02）：`shared/i18n/*.tsv` 与各端
        // `*.lproj/Localizable.strings` 是查表数据，不是可拆的源码；按数据资产放行，
        // 与上面的词库/索引同一条口径。
        || rel.starts_with("shared/i18n/")
        || rel.contains(".lproj/")
}

/// 生成物（按**文件名**，任何目录下都算）。`Cargo.lock` 是 cargo 生成并**重写**的锁文件
/// （本仓 730 行，行数由依赖图决定，手改无意义）—— 它不是源码，归「生成物」那一类。
/// ⚠️ 按名字放行的只有**两类**：这个（生成物）与 [`is_transient`]（原子写的中间态）。
/// 再有超线的**源码**不许往这两类里塞 —— 那是拆文件的事。
fn is_generated(name: &str) -> bool {
    // gradle-artifacts.json 与 Cargo.lock 同类：逐工件 URL/SHA-256 的锁定清单。
    name == "Cargo.lock" || name == "gradle-artifacts.json"
}

/// **原子写的中间态**（写完即 rename，正常生命周期毫秒级）。
///
/// 两种形状都有真源，不是猜的：本仓三处原子写用**裸 `.tmp` 后缀**
/// （`crates/engine-data/src/user_words.rs` 的 `TMP_SUFFIX`、
/// `crates/fcitx5-opi/src/data_dir.rs:56`、`scripts/gen_*.py`）；而实测把本门禁撞红的
/// 那一次是 `macos/README.md.tmp.3092002.f8814231013a`（`tmp` + pid + 随机）。
///
/// 为什么必须排除：这类文件是**瞬时**的 —— 并发树里别的分身在原子写时，本门禁会周期性
/// 假红，而那种红**重跑就没了、不可复现**，最容易被当成真回归去查半天（2026-09-28 实测；
/// 两个形状都实测过：修前各自报 `501 行`）。
fn is_transient(name: &str) -> bool {
    name.ends_with(".tmp") || name.contains(".tmp.")
}

fn walk(dir: &Path, root: &Path, out: &mut Vec<PathBuf>) {
    let Ok(entries) = std::fs::read_dir(dir) else {
        return;
    };
    for e in entries.flatten() {
        let p = e.path();
        // 符号链接一律不跟：避免环，也避免把仓库外的树拉进来。
        let Ok(ft) = e.file_type() else { continue };
        if ft.is_symlink() {
            continue;
        }
        let name = e.file_name().to_string_lossy().into_owned();
        if ft.is_dir() {
            if !dir_is_excluded(&name) {
                walk(&p, root, out);
            }
        } else if let Ok(rel) = p.strip_prefix(root) {
            let rel = rel.to_string_lossy().replace('\\', "/");
            if !name.ends_with(".md")
                && !is_generated(&name)
                && !is_transient(&name)
                && !path_is_excluded(&rel)
            {
                out.push(p);
            }
        }
    }
}

/// **行数**（不是 `wc -l`）：末尾无换行符的最后一行照样计入。
///
/// ⚠️ `str::lines()` **本来就是这个语义**（末尾的换行符不额外产生一行，末行缺换行符
/// 也照样算一行）—— 所以直接数就对了，**不要再补 `+1`**：我第一版顺手补了，
/// 结果「500 行且末行无换行符」这个**合法**文件被报成 501 而假红（M2b 边界探针抓到的）。
fn line_count(src: &str) -> usize {
    src.lines().count()
}

#[test]
fn no_source_file_exceeds_500_lines() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR"))
        .parent()
        .and_then(Path::parent)
        .expect("crates/opi-ffi → 仓库根")
        .to_path_buf();
    let mut files = Vec::new();
    walk(&root, &root, &mut files);

    let mut over: Vec<(usize, String)> = Vec::new();
    let (mut text, mut binary) = (0usize, 0usize);
    let mut seen: Vec<String> = Vec::new();
    for p in &files {
        let Ok(bytes) = std::fs::read(p) else {
            continue;
        };
        let Ok(src) = String::from_utf8(bytes) else {
            binary += 1;
            continue;
        };
        text += 1;
        let rel = p
            .strip_prefix(&root)
            .unwrap_or(p)
            .to_string_lossy()
            .replace('\\', "/");
        let n = line_count(&src);
        if n > LIMIT {
            over.push((n, rel.clone()));
        }
        seen.push(rel);
    }
    over.sort_by(|a, b| b.cmp(a));
    println!("\n500 行门禁：扫到文本源码 {text} 个（跳过二进制 {binary} 个）");

    // 非空转护栏：遍历真的走到了每一个角落 —— 少了文件就是「门禁对它们失明」。
    // 这几个是**跨目录**挑的，含一个**未跟踪**的拆分产物（`git ls-files` 会漏的那种）。
    for must in [
        "crates/engine-core/src/keys.rs",
        "crates/opi-ffi/src/cabi.rs",
        "crates/fcitx5-opi/cpp/opi_json.h",
        "harmony/entry/src/main/cpp/opi_ffi.h",
        "ios/OpiEngine.swift",
        "macos/OpiEngine.swift",
        "shared/pet/OpiPet.kt",
    ] {
        assert!(
            seen.iter().any(|s| s == must),
            "{must} 没被扫到 —— 遍历坏了（或它被挪走/改名了），先修遍历再谈行数"
        );
    }
    // 再一条：**每一棵源码树都得有文件被扫到** —— 这条比数字更准，专门抓
    // 「某条排除规则把整棵树吃掉了」（那才是真失明，且不会随文件增删误报）。
    for tree in [
        "crates/", "android/", "ios/", "macos/", "harmony/", "desktop/", "shared/", "scripts/",
    ] {
        assert!(
            seen.iter().any(|s| s.starts_with(tree)),
            "{tree} 下一个文件都没扫到 —— 排除规则吃掉了整棵树"
        );
    }
    // 兜底下限：只用来抓「遍历整个坏掉」。实测 268 个（2026-09-28，与独立 find 口径
    // 259 文本 + 12 二进制交叉核对过，本遍历还多出 9 个点文件）；正常增删文件不该碰它。
    // ⚠️ 上面那个 268 是**当时值**，别当当前条数读（加排除项、增删文件都会让它漂）。
    // 当前数字以本门禁每次 `--nocapture` 打印的「扫到文本源码 N 个」为准（真正的护栏是
    // 下面的 `text >= 200`，这个数不承重）。
    assert!(
        text >= 200,
        "只扫到 {text} 个文本源码 —— 遍历坏了（正常是两百多个）"
    );

    assert!(
        over.is_empty(),
        "有 {} 个源码文件超过 {LIMIT} 行：\n  {}\n拆文件（按职责/测试模块切），别改这条上限",
        over.len(),
        over.iter()
            .map(|(n, f)| format!("{n:>5} 行  {f}"))
            .collect::<Vec<_>>()
            .join("\n  ")
    );
}
