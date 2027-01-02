# 贡献指南

OPI 欢迎两类贡献：**代码**与**词库数据**。两者流程不同，其中词库数据涉及第三方许可证，请务必先读第 2 节。

## 1. 代码贡献

### 构建与测试

```bash
cargo test --workspace                   # 单元 + 集成 + 属性测试
cargo clippy --workspace --all-targets -- -D warnings   # 门禁：零警告
cd android && ./gradlew testDebugUnitTest   # Android 单测
cd android && ./gradlew assembleDebug       # 构建 debug APK（cargokit 编译 opi-ffi 三 ABI .so）
cargo build --release -p fcitx5_opi         # Linux 插件（C++ 胶水另需 fcitx5-dev）
cd desktop && ./gradlew package             # Windows 候选窗（Compose Desktop）
./target/debug/opi-tools --version          # 版本号 + 小欧
```

> `cd android && ./gradlew assembleDebug` 需要机器上有 `dart`（cargokit 的构建工具是 Dart 写的），
> 缺了会在 `cargokitCargoBuildOpi_ffiDebug` 上报 `dart: command not found`（退出码 127）。
> 只跑单测不需要它。

### 要求

- **`cargo clippy --workspace --all-targets -- -D warnings` 必须零警告** —— 这是项目的硬门禁，CI 会拦。
- **`cargo test --workspace` 必须全绿**，新增行为请带测试。
- 引擎层（`crates/engine-core`）**禁止引入 IO 与平台依赖**：它是纯逻辑内核，也是唯一能在任何主机上跑测试的一层。
- Windows TSF 代码在 `#[cfg(target_os = "windows")]` 下，在 Linux 上**不参与类型检查** —— 改动 `crates/tsf-opi` 时请确认 CI 的 Windows 目标检查通过。
- 各端（Android / Linux / Windows / iOS）共享同一套模式整数与输入语义，改语义请各端一起改。
- **新增源码文件请照既有文件加 SPDX 头**（版权与许可机器可读）：C 系语言用
  `// SPDX-FileCopyrightText: 2026-2027 erik.xyz` + `// SPDX-License-Identifier: MIT`（Rust / Kotlin / Swift / ArkTS / C），
  Python 把同样两行的 `//` 换成 `#`，且必须**放在 shebang 之后、模块 docstring 之前**
  （`#!` 行必须仍是第 1 行，否则 `./scripts/xxx.py` 会被当 shell 脚本执行；也不要插进 docstring 里面，那会污染 `__doc__`）。
  **数据文件（`data/raw/*.tsv`）与 `.opid` 不要加 MIT 头** —— 它们不是 MIT 许可，见第 2 节。
- **界面文案不要直接写中文**：代码中的提示/设置/关于页文案用英文键（`t("...")` / `OpiText.t("...")`），中文译文登记在 `shared/i18n/en-zh.tsv`（英文键 → 中文）；数据展示值（皮肤名、候选词等）保持原样。各端查表实现见 Android/桌面 `UiText.kt`、鸿蒙 `I18n.ets`、iOS/macOS `OpiLanguage.swift`。
- 保持文件在 500 行以内；提交信息用 `type(scope): 描述` 格式。

## 2. 词库数据贡献

**这一节比代码节重要**：词库数据来自第三方，许可证不是 MIT。

### 许可证合规（必读）

- **本仓库代码**：MIT（见 [`LICENSE`](LICENSE)）。
- **视觉资产**：小欧形象/贴纸、应用图标、文档与 README 展示图等是**项目专有资产（不是开源内容）**，商业使用需书面授权，个人非商业可随未修改的官方发行版原样使用；见 [`ASSETS-LICENSE.md`](ASSETS-LICENSE.md)。第三方数据许可不受影响。
- **词库数据**：按上游许可证**单独声明**，**不是 MIT**。当前上游含 **LGPL-3.0**（rime-luna-pinyin / rime-terra-pinyin / rime-stroke）、**Apache-2.0**（rime-pinyin-simp）、**GPL-3.0-only**（rime-ice，2026-10-11 起并入 `luna.opid`）、**MIT**（chinese-xinhua · THUOCL · 本项目自撰的人工表 brand_terms / new_words / reading_overrides / surnames / slang / proverb_terms / dialect_terms · 康熙字典 shunshi-kangxi-core）、**Apache-2.0**（OpenCC 的 ST/TSPhrases/ST/TSCharacters，繁简转换表）、**Unicode License**（Unihan）与 **CC-BY 3.0**（英文联想词源）。逐条来源与许可证见 [`data/raw/LICENSES.md`](data/raw/LICENSES.md)。

因此：

1. **提交词表改动即是对上述上游数据的派生**。合并产物的分发许可按**最严来源**：`luna.opid` 因含 GPL-3.0-only 层而**整体按 GPL-3.0 分发**（含随产物提供上游数据的义务）；`trad.opid` 自 2027-01-02 起含由 `luna.opid` 转换的 `trad_from_simp.tsv`，同样**整体按 GPL-3.0 分发**。请确认你接受这一点。
2. **新增任何数据来源，必须先在 `data/raw/LICENSES.md` 中登记**：文件、来源 URL、许可证、生成方式。**来源不明的一律不接受**；许可证必须与合并产物相容 —— **CC-BY-SA / CDDL / 无许可声明**不接受（share-alike 或条款不明会把产物锁死），**要在现有集合之外引入新的 copyleft 来源前先开 issue 裁决**。
3. **不要把上游词表内容粘进 MIT 许可的源码文件**（`.rs` / `.kt` / `.py` 脚本的逻辑本身可以 MIT，词表内容不行）。词表内容只放 `data/raw/*.tsv`。
4. 引用上游数据时保留其版权声明与许可证文本，不要删除。

### 改动流程

```bash
# 1. 改源数据 —— 只改 data/raw/*.tsv（或改 scripts/ 下的生成脚本后重新生成）
#    繁体：python3 scripts/gen_trad_dict.py          （需网络，自行拉取 Unihan + terra 上游）
#    繁体现代词：python3 scripts/gen_trad_modern.py （需 OpenCC CLI；pinyin_simp + 人工表
#                做词组级 s2t，生成 data/raw/trad_modern.tsv）
#    繁体词组对应层：python3 scripts/gen_trad_from_simp.py [--opencc opencc]
#                （需 OpenCC CLI 1.1.9；从入库 luna.opid 的全部多字词组做 s2t 转换，
#                 生成 data/raw/trad_from_simp.tsv；--check 校验产物与当前 luna 一致；
#                 使用 --opencc 指定可执行文件）
#    繁体专形成语：python3 scripts/gen_trad_idioms.py
#                （从 pinned chinese-xinhua idiom.json 提取简库丢弃的 135 条繁体专形成语，
#                 生成 data/raw/trad_idioms.tsv）
#    康熙补充：python3 scripts/gen_kangxi_extra.py [--luna <合并前的 luna.opid>]
#                （离线；只补 trad/luna 还没有的 (字,读音)，生成
#                data/raw/kangxi_{trad,luna}.tsv。部署副本已含差集时必须给基线，
#                否则 luna 差集会算成 0 条）
#    村名/扩展专名（2027-01-01）：
#      python3 scripts/gen_village_terms.py   # 需网络/缓存：modood villages.csv → village_terms.tsv
#      data/raw/{geo,scenic,legend,proverb,dialect,name}_terms.tsv 为人工/Wikidata 快照词表（word\tpinyin）
#      （proverb_terms.tsv 谚语俗语、dialect_terms.tsv 河南话为项目自撰，MIT；2027-01-02 加）
#    简体外部层：python3 scripts/gen_extra_phrases.py（需网络；生成 data/raw/extra_phrases.tsv，
#                gen_luna_dict 会自动读它 —— 只改 brand_terms / new_words / reading_overrides
#                / surnames / slang / 上述 *_terms.tsv 时也要重跑它）
#    英文压缩包：python3 scripts/gen_en_pack.py（离线；en_words.tsv → en_words.pack）
#    简体：python3 scripts/gen_luna_dict.py <luna_pinyin.dict.yaml> > /tmp/luna_merged.tsv

# 2. 合并并编译成 .opid（compile 一次只吃一个输入；繁体是六份 TSV 拼接后编译）
cat data/raw/trad_hanzi.tsv data/raw/trad_phrases.tsv \
    data/raw/trad_modern.tsv data/raw/trad_from_simp.tsv \
    data/raw/trad_idioms.tsv data/raw/kangxi_trad.tsv > /tmp/trad_merged.tsv
# 辅助码表（笔画/五笔）用 v3 去偏移紧凑格式：python3 scripts/gen_wubi_dict.py / gen_stroke_dict.py
# 内部已执行 compile --packed；手编等价命令：opi-tools compile --packed <tsv> <opid>
# luna：gen_luna_dict 的 stdout 是基线；先编成临时 opid，再与康熙差集合并
# （也可对已有部署副本幂等重跑：python3 scripts/merge_luna_kangxi.py > /tmp/luna_merged.tsv）
cargo run -p opi-tools -- compile /tmp/luna_merged.tsv /tmp/luna_base.opid
python3 scripts/merge_luna_kangxi.py --luna /tmp/luna_base.opid > /tmp/luna_merged.tsv
cargo run -p opi-tools -- compile --compact /tmp/luna_merged.tsv  data/generated/luna.opid
cargo run -p opi-tools -- compile data/raw/fallback.tsv data/generated/fallback.opid

# 联想资产（Spec §3.8 + 2027-01-01 质量修订）：发布产物必须带词索引与小表，否则没有联想。
# 小表按词边界最长匹配取根与后缀（2–4 字），过滤数字模板/三连重复/行政区划碎片，
# 默认跳过 extra_phrases 末尾 order<500000 的扩展地名/人名层；rank = 出现次数。
python3 scripts/gen_assoc_table.py --opid android/app/src/main/assets/luna.opid \
    --phrases data/raw/extra_phrases.tsv \
    --out data/generated/luna.assoc.tsv --roots 8000 --cap 4 --min-count 1
python3 scripts/gen_assoc_table.py --opid data/generated/trad.opid \
    --phrases data/raw/trad_phrases.tsv \
    --out data/generated/trad.assoc.tsv --roots 8000 --cap 4 --min-count 1
# 第 2 步的 luna/trad 最终编译改成带这两个开关（luna 用 v2 紧凑格式，源词库+组合编码）：
cargo run --release -p opi-tools --bin opi-tools -- compile \
    --compact --word-index --assoc data/generated/luna.assoc.tsv \
    /tmp/luna_merged.tsv data/generated/luna.opid
cargo run --release -p opi-tools --bin opi-tools -- compile \
    --compact --word-index --assoc data/generated/trad.assoc.tsv \
    /tmp/trad_merged.tsv data/generated/trad.opid

# 3. 校验（校验和 + 条目顺序两道）
cargo run -p opi-tools -- verify data/generated/trad.opid
cargo run -p opi-tools -- verify data/generated/luna.opid   # 读样本查询做排序质量人眼抽检（见下）

# 4. 更新部署副本（android assets 里的才是运行时真正加载的那份）
#    注意：改了简体词组后需重跑 gen_trad_from_simp.py 再重编 trad.opid，
#    保证「简体词组库 → 对应繁体词组」同步。
cp data/generated/trad.opid android/app/src/main/assets/trad.opid
cp data/generated/luna.opid android/app/src/main/assets/luna.opid
sha256sum data/generated/luna.opid android/app/src/main/assets/luna.opid  # luna 无自动绑定门禁，手动核

# 5. 跑门禁测试
cargo test --workspace
cargo test -p opi-tools --test trad_coverage    # GB2312 单字全覆盖门禁
```

### 两道门禁和一个手工检查

- **`trad_coverage`（自动，硬门禁）**：GB2312 6763 个单字逐一 `query(pinyin)` 断言有候选。任何删字、改拼音都会撞上它。
- **`cli` / `m2_integration`（自动）**：编译产物可加载、可查询、损坏可回退。
- **排序质量（人工，必做）**：门禁只保证「有候选」，不保证「候选对」。词频改动请**手动实测**常用输入，例如简体 `fa` 应出 `发`、`nihao` 应出 `你好`，繁体模式同理。历史上 luna 的 rime 原始权重曾让 `樊/泛` 压过 `发`，靠脚本按 GB2312 常用度重排才修好 —— 这类回归只有人眼能发现。

`luna.opid` 是本地重编产物、不入库（`data/generated/.gitignore`），部署副本在 `android/app/src/main/assets/`；`fallback.opid` 与 `trad.opid` 入库。语义小表 `data/generated/{luna,trad}.assoc.tsv` 入库（`dict_crosslayer` 按它现场重编比对字节）；`--assoc` 给空文件等于不开联想（尾部 bit1 不置位），旧二进制读新库不受尾部扩展影响。

## 3. 提交与 PR

- 一个 PR 只做一件事；不要在同一个 PR 里既改代码又重编词库，除非二者确实相关。
- PR 描述里写清：改了什么、**怎么验证的**（跑了哪条命令、看到什么结果）。无法验证的部分（如真机触摸、目标平台验收）请明确标注为未验证。
- 不要提交构建产物、`target/`、`.env` 或任何密钥。


## 4. 发版检查清单

1. **合并 dev → main 时移除 dev-only 文件**：`site/`（站点真源）与 `docs/promo/` 只保存在 `dev`；发布树的 main 不携带它们。合并后执行 `git rm -r --cached site docs/promo` 并提交（工作区副本可保留在 dev 检出中）。发布流水线默认从 `manifest_ref=dev` 读取 `site/version.json`，部署站点也应在 `dev` 检出上执行 `scripts/deploy-site.sh`。
2. **统一版本号**：`bash scripts/check-versions.sh` 必须通过（main 无 `site/` 时自动跳过站点门禁）；同步 `dev` 上站点 `version.json` 与首页/英文页的版本号。
3. **重建全部平台产物并回填清单**：Android / Windows / Linux（deb+rpm）/ macOS / iOS / HarmonyOS / 引擎与词库组件；用实际文件回填 `site/version.json` 的 `size` 与 `sha256`，并更新两首页静态兜底体积。
4. **门禁**：`python3 -m unittest discover -s scripts/tests`、`cargo test --workspace --locked`、桌面/Android Gradle 测试、actionlint、`OPI_VERIFY_HASH=1 bash scripts/check-versions.sh`；确认没有任何档位内置 `assets/asr` / `Resources/asr` / `rawfile/asr`，且安装包低于 100 MB。
5. **发布后**：`python3 scripts/verify-release.py --hash`，并确认 `dev` 上站点文案（不内置模型、完整包指向同一份轻量产物）与 `version.json` / Release 资产一致；如 `manifest_ref` 不是默认 `dev`，手工触发 attach-release/packages 时显式填写。
