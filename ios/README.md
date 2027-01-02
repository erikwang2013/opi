# OPI iOS 端 —— **草案：CI 已真编译，从未上机运行**

> ## ⚠️ 先读这段
>
> **2026-10-15 订正（原来那句「一个字符都没有编译过」已不成立）**：`apple.yml` 的
> iOS job 会用 `swiftc ios/*.swift`（`-typecheck` + `-emit-library` + `-emit-executable`）
> 把**本目录全部 Swift** 真编译一遍，2026-10-15 首次全绿（run `38602472946`）——
> **编译这一关过了**，而且当场抓出过一处真错（`RarePanel.swift` 在闭包里写 `continue`）。
> ⚠️ 但**「编过」不等于「能用」**：这些代码**从未在设备或模拟器上运行过**，
> 行为、布局、面板点击链全部未验证。**不要把这里当成「iOS 端已完成」。**
>
> **2026-10-18 追加**：表情页布局改写（`EmojiPanel.swift` 重写 + `EmojiGridView.swift` /
> `KaomojiData.swift` / `PetEmojiTable.swift`），以及「自有」贴纸三件（`PetStickerImages.swift`
> 内嵌 PNG / `PetStickerClipboard.swift` 剪贴板回退 / `EmojiFilter.swift` 语法过滤拆分）
> **尚未经过 CI**；下一次 apple.yml 才是它们的首编。在那之前，上面那句「整目录 Swift 编过」
> 只对 2026-10-15 的树成立。
>
> **2026-10-19 追加**：自有贴纸改为动画 GIF（新增生成物 `PetStickerGifs.swift`，面板与
> 剪贴板优先 GIF）；字体/映射改为运行时内嵌（新增生成物 `PetEmojiFont.swift`，`viewDidLoad`
> 注册 family「Opi Emoji」）。本仓没有 Xcode 工程，因此**不写 `UIAppFonts`、不放 bundle
> 资源**；CoreText 对 SVG/CBDT 色表的支持很可能缺失（见下方表情页一节）。这三处同样
> **未过 CI、未上机**。
>
> **2026-10-20 追加**：新增最小宿主 App `HostApp/OpiApp.swift`（键盘扩展不能独立安装）；
> `scripts/apple/package-ios.sh` 现在会组装 `Opi.app`（内嵌 `PlugIns/OpiKeyboard.appex`、
> `luna/trad/stroke/wubi86` 词库、`rare_index.tsv` 与宠物图标），并产出
> `opi-ios-keyboard-<版本>-unsigned.ipa`。它仍是**未签名** IPA：iOS 不会直接安装，
> 需用 Sideloadly / AltStore 以用户自己的 Apple ID 重签；**签名后的真机运行仍未验证**。
>
> **同日（用户裁决）**：删除 `PetEmojiFont.swift` 与全部 PUA 字体路径，自有贴纸仍用原
> GIF/PNG + 「小欧·」标签兜底；iOS 没有设置页，`EmojiPanel.showOwn = false` 让
> **「自有」子页缺省隐藏**（要显示改这一个常量并重编）。
>
> **2026-10-20 订正（编译状态）**：`apple.yml` 的 iOS job 已在 run `39425977787`（739df45）
> 用 `swiftc ios/*.swift` 把**当前全部 Swift** 编过（typecheck + 真编 + 静态链接），
> 新增的工具条/皮肤/面板/宿主 App 都在内。上面 2026-10-18/19/20 各条里的「未过 CI」
> 只对当时的树成立。**仍未上机运行**：行为、布局、点击链依旧零验证。
>
> **2026-10-21 追加（用户报障修复 / 对齐 Android）**：工具条最前加项目宠物；新增
> 键盘内「设置」齿轮面板（`SettingsPanel.swift`，常用/按键/外观/符号与表情/关于的可用
> 子集）与 `HostApp/OpiApp.swift` 的启用/设置指引（宿主与扩展无 App Group，宿主不摆
> 假开关）；输入模式/键盘模式面板表头改为「返回箭头独立一行 + 标题」，面板在单手模式下
> 保持全宽；皮肤卡子视图不再吞点击；英文切回中文走 `applyInputMode(上次中文模式)`；
> 工具条/候选栏做 320–430pt 宽度适配。run `39486273199`（a62a3f3）Apple CI 已把当前
> 全部 Swift 真编译通过；**仍未上机**，布局与点击链需真机验证。
>
> **2026-10-21 第二轮（候选/左列/默认模式）**：C ABI 已有 `opi_candidate_readings` /
> `opi_pin_reading`。9 键左列在输入中显示候选读数（点行钉读音），英文 26 键左列显示
> 候选词（点词上屏）；候选栏改为固定槽位 + 最右 `⌄`，平铺候选见
> `CandidateTiledPanel.swift`；输入框不再显示 marked text；输入模式持久化、缺省 9 键
> （`InputModePreference.swift`）。下方「无 `opi_candidate_readings`」「9 键左列恒标点」
> 与「输入模式不持久化」只对 2026-10-21 之前成立。**Apple CI run `39516620244` 已把本轮全部 Swift 真编译并产出 IPA（未签名）**；真机行为仍未验证。
>
> **2026-10-21 打包裁决（用户原话「所有都打包一起，不要有额外其他文件」）**：
> `scripts/apple/package-ios.sh` 的 `dist/apple/ios/` 最终**只留一个** unsigned IPA
> （宿主 App、扩展、`luna/trad/stroke/wubi86`、`rare_index.tsv`、图标全在包内）；
> xcframework/扩展目录/宿主 `.app`/临时 Payload 只在构建期存在，退出时清理。
> `apple.yml` 的 iOS artifact 也只上传 `*.ipa`。
>
> **2026-10-21 第三轮（输入法内切换 / 符号面板）**：所有面板「‹ 返回」统一走
> `returnToCurrentInputMode()`，从设置进入的子面板也直接回当前模式键面（`settingsReturn`
> 两级导航删除）；中/英与简繁只换引擎/键面，唯一调用 `advanceToNextInputMode()` 的是
> 每种键面（9/大9/14/26/笔画及数字层）左下角的 🌐；符号面板用 `CTFontCreateForString`
> 取回退字体判字形，全被过滤时退回不过滤；符号面板补上「‹ 返回」。
> **Apple CI run 39552112961 已真编译并产出 IPA；真机未验证**。
>
> **2026-10-22（新版本检测 / 工具条齿轮前置）**：设置与关于面板共用
> `UpdateChecker` + `UpdateStatusView`，从 `https://opi.erik.xyz/version.json` 异步检测
> （4s 超时、语义化数字比较）；发现新版本显示「发现新版本 vX（当前 vY）」+「前往下载」，
> 下载固定 `https://opi.erik.xyz/download`；打开设置自动检测，失败只在手动检测时显示原因，
> 无完全访问时自动检测静默跳过。工具条图标顺序改为
> 表情/皮肤/输入模式/键盘模式/**齿轮**/关于/收起。**本轮未编译，等 Apple CI**。
>
> **2026-10-28（用户词落盘 / 待提交文本 / 引擎版本 / 读屏名）**：新增
> `UserWordsStore.swift` —— 用户词 JSON 由引擎导出/导入，写到扩展容器
> `Library/Application Support/opi/opi_user_words.json`（无 App Group，宿主 App 看不到）；
> 启动导入、提交后 1.5s 防抖写回、`viewWillDisappear` 立即落盘、设置面板「清除用户词库」
> 连文件一起删；0 字节 / 非 UTF-8 / 引擎拒收只 NSLog 并保留原文件。C ABI 新增
> `opi_pending_text` / `opi_engine_version`（`macos/OpiFFI.h` 声明，`ios/OpiFFI.h` 转发）：
> 「输入模式」面板换布局前把**已确认未提交**片段上屏（`set_scheme` 不清
> `pending_segments`，读完须 `clear()` 防重复提交；未确认缓冲仍丢弃，见缺口表）；
> 9/14/笔画的简繁键改走新出口 `opi_switch_language`（换模式不换方案、**保缓冲**，
> 与 Android `ImeStateModeKeys` 同一条，不再丢打了一半的拼音）；另加 `opi_page_size`
> （`PAGE_SIZE` 的唯一宿主载体，本端按页出口走、未接）。关于页并列显示 App 与引擎
> 版本（不一致时两个都显示）；`KeyButton` 给 ⌫/⇧/🌐/空格/回车等补 VoiceOver 读屏名。
> **本轮未编译（等 Apple CI）、未上机**。下方「没有用户词落盘」「无待提交文本出口」
> 「无引擎版本出口」「没有读屏名」「切简繁会清缓冲」只对 2026-10-28 之前成立。
>
> 本目录的代码是在 Linux 上写的：本机没有 macOS、没有 Xcode、没有 Apple SDK，
> `import UIKit` 就断 —— 编译发生在 **CI 的 macOS runner** 上，不在开发机。
> 改完 Swift **先推一次让 CI 编**，再谈别的（本地读不出来的错，编译器一秒钟就报）。
>
> 这份东西的定位是：**给 Mac 开发者的起点 + 精确契约**。
> 它替你省掉「从零读 C ABI、从零搭键盘骨架」的时间，
> **不**替你做「代码能跑」这件事。
>
> 本项目已经被「没被编译器看过的代码」坑过两次，不要让它成为第三次：
> - **fcitx5 C++**：写在仓库里、README 记着「待验收」，一编译发现 7 处 API 误写
>   （连 `fcitx::InputMethod` 这个类都不存在）
> - **Windows TSF**：README 记着「完成，待在 Windows 上验收」，实测
>   `DllGetClassObject` 恒返 `CLASS_E_CLASSNOTAVAILABLE`、无 CLSID、
>   文本插入从未实现 → 整个端不可用
>
> 所以：**本目录里经过验证的有两样** ——「Rust 侧能为 iOS 目标编译」与
> 「整目录 Swift 能被 `swiftc` 编过（CI，2026-10-15 起）」；**行为全部是待验证的草案**。

---

## 在 Mac 上第一件要做的事

**顺序不能反：先编译，再补功能。** 不要一上来就改 UI、也不要先看功能对不对 ——
在 Swift 代码从未过过编译器的情况下，「写得对不对」这个问题还没有意义。

```
第 1 步：建 target，让它编译过
  在 Xcode 里新建 Keyboard Extension target（不要用本目录的 Info.plist 当权威，
  用 Xcode 模板生成的做逐键比对），把 ios/*.swift 加进去，
  SWIFT_OBJC_BRIDGING_HEADER = ios/OpiFFI.h。
  → 目标：编译通过（大概率要修一堆 API 名字，见下方「最不确定的 API」）。
  → 此时功能仍然一个都不能用，这是正常的。

第 2 步：plutil -lint ios/Info.plist，并与 Xcode 模板逐键比对。

第 3 步：按下方「构建集成」把 libopi_ffi.a 弄出来，链接进去，
  确认符号全部能解析 —— **不要照抄任何写死的个数**（本仓到过 19 → 20 → 22 → 28 → 31；
  从没有过 25，别再把它当历史抄进去），全称与当前数量以 `crates/opi-ffi/src/cabi.rs`
  与 `crates/opi-ffi/tests/c_abi_contract.rs` 那道门禁为准。
  → 目标：链接通过 + 真机装上后能在设置里看到这个键盘。

第 4 步：在真机上打开、打一个 "ni" 看有没有候选。
  → 到这一步才算「iOS 端能用」的第一天。

第 5 步之后才是：补 UI、补符号面板、补用户词持久化。
```

（2026-10-14 新增的六个文件 —— 输入模式/9 键/14 键/笔画/生僻字那一批 —— 各自的
**首查项**在「输入模式（2026-10-14 加）」一节的「本机核不了的」里，按那里的次序过一遍。）

**不要跳过第 1 步去「顺手重构一下分层」。** 这份代码的分层是按
「Rust 侧是唯一逻辑真源」设计的，改之前先读
`crates/engine-core/src/router.rs` 的模块头注释（那里解释了为什么
路由表不能再抄第四份）。

---

## 文件清单

| 文件 | 作用 |
|------|------|
| `OpiFFI.h` | **转发头**，`#include "../macos/OpiFFI.h"`。C ABI 的声明只有那一份，这里故意不重抄（本项目已被「同一语义抄三份」坑过） |
| `OpiEngine.swift` | C ABI 薄桥：`OpiString` 所有权、`opi_key_event` → Swift 枚举、JSON 候选解码、符号库三个出口、表情两出口（2026-10-13） |
| `OpiEngineScheme.swift` | 方案族包装（2026-10-14）：`scheme()`/`setScheme`/`shuangpinLayout()`/`setShuangpinLayout`/`loadStroke`。拆出来是因为主文件顶在 500 行上；拆法照 Rust 的族边界（`cabi_scheme.rs`） |
| `OpiEngineWubi.swift` | 五笔旋钮族包装（2026-10-14）：`loadWubi` + 五个旋钮（风格/混入/个数/回车/自动上屏）。同上，对应 `cabi_wubi.rs`。**本文件没有任何 iOS 调用方**（没有设置界面） |
| `KeyboardKeys.swift` | 「一个键是什么」：`KeySpec` / `KeyFallback` / `KeyboardFunctionKey` / `KeyButton`。不含布局。2026-10-14 加了 `fontSize` / `longPressFunction` 两个字段；2026-10-20 加了 `.showSkin` / `.showKeyboardModes` / `.showAbout` / `.closeKeyboard` / `.toggleTraditional` / `.segment` 等功能键 case |
| `KeyboardTheme.swift` | 皮肤与键盘模式（2026-10-20）：12 款皮肤、12 个色板角色（值逐字抄 Android `Palette.kt`）、优先级「长辈 > 暗光 > 皮肤」、长辈字号 1.18。另含控制器扩展 `applyTheme` / `openExternal` / `cycleMode` / `modeKeyLabel`。（CI 已编译，未上机） |
| `KeyboardPreferences.swift` | 本端偏好（UserDefaults，2026-10-27 从 `KeyboardTheme.swift` 拆出 —— 那边原本正好 500 行，iOS 26 顶部适配的注释一加就撞 500 行门禁）：皮肤 / 键盘模式 / 引擎开关的读写，语义一字未动。 |
| `KeyboardToolbar.swift` | 顶部工具条（2026-10-20，2026-10-22 齿轮前移）：表情 / 皮肤 / 输入模式 / 键盘模式 / 齿轮（设置）/ 关于 / 隐藏「中」/ 收起键盘；齿轮是 iOS 本端入口（Android 设置是独立页），其余次序对齐 `ImeToolbar.kt`。SF Symbols，缺符号时退文字。（CI 已编译，未上机） |
| `UpdateChecker.swift` | 新版本检测（2026-10-22）：异步读 `https://opi.erik.xyz/version.json`（4s 超时、语义化数字比较），设置/关于共用 `UpdateStatusView`；失败只在手动检测时报原因，无完全访问时自动检测静默跳过。「前往下载」固定 `https://opi.erik.xyz/download`，不读端点里的 `download` 字段。**本轮未编译，等 Apple CI** |
| `KeyboardPanels.swift` | 工具条打开的四个面板（2026-10-20）：`SkinPanel`（12 卡 + 3×4 小键盘预览）、`KeyboardModePanel`（繁体 / 单手 / 悬浮 / 游戏 / 暗光 / 长辈）、`AboutPanel`（版本文案与外链）、`KeyboardPanelHeader`。（CI 已编译，未上机） |
| `KeyboardPanelHost.swift` | `KeyboardLayout` 的面板装配扩展（2026-10-20）：工具条回调、七个面板的摆位、顶部槽位切换（候选栏 ⇄ 工具条）、主题下发、单手宽度约束。从 `KeyboardLayout.swift` / `KeyboardViewController.swift` 拆出（500 行门禁） |
| `KeyboardLayout.swift` | 键盘 UI 骨架的视图装配：候选栏（含翻页）+ 字母/数字层 + 触摸接线 + 外部刷新入口 + 面板摆位（2026-10-20 起摆位在 `KeyboardPanelHost.swift`，本文件只留视图与键位）。**不含**键位表与尺寸算式（见下两行） |
| `InputModes.swift` | 输入模式（2026-10-14）：九项枚举（`InputMode`）与三根轴的映射、各模式的**键位表**（26/9/14/笔画）。**不含**视图装配；控制器的落地动作在 `InputModeApply.swift`（2026-10-23 拆出） |
| `InputModeApply.swift` | 选中输入模式后的控制器动作（2026-10-23 从 `InputModes.swift` 拆出）：持久化、可选码表懒加载、`setScheme`/`switchMode`、一次合并键面重建、`toggleTraditional` / `updateModeLabel`。⚠️ 本机无 UIKit，只过 CI |
| `KeyboardNumbers.swift` | 数字层（123）的两条专门逻辑（2026-10-23）：数字键**直提**（拼音 9 键方案下 2–9 是引擎输入键，送进去会被吞）与进数字层前收掉拼音组合。⚠️ 本机无 UIKit，只过 CI |
| `ModeKeyRenderer.swift` | `[ModeRow]` → 视图树的**尺寸算式**（2026-10-14 从 `KeyboardLayout` 搬出）。含「列」形状（9 键的标点列/右功能列）与行高权重 |
| `InputModePanel.swift` | 输入模式**菜单**（2026-10-14）：九项 chip，选中即换；2026-10-20 起左上角返回箭头（原右上角关闭已撤）。摆位在 `KeyboardLayout`，语义在 `applyInputMode` |
| `RarePanel.swift` | 生僻字面板（2026-10-14）：`RareIndex`（TSV 解析）+ 部首→笔画→字三级状态机，提交直提。索引 `rare_index.tsv` 由 `package-ios.sh` 拷进 appex（2026-10-20 起；缺文件则打包硬失败） |
| `SymbolPanel.swift` | 符号层的网格（竖向滚动）。数据来自 `OpiEngine.commonSymbols()`，点击直提。另含 `canRender`（字形判定，表情层共用） |
| `EmojiPanel.swift` | 表情页（2026-10-18 改为 Android 同布局）：顶部 `[‹ 返回][自有 \| Emoji \| 颜文字][🔍]` + 底部分类条 + 两套工具条。Emoji 数据来自 `OpiEngine.emojiSymbols()`/`emojiGroups()`，自有 = 4 列贴纸网格（点击复制图片），颜文字来自内嵌数据。**2026-10-20 起「自有」缺省隐藏**（`showOwn = false`；无设置页）。（这次改写 CI 已编译，未上机） |
| `EmojiGridView.swift` | 表情页的网格（2026-10-18）：固定列数、显式行高、贴纸格 / 文本格两套；滚动位置回调给面板反推分类高亮。从 `EmojiPanel` 拆出（500 行门禁） |
| `EmojiFilter.swift` | 引擎表情表 → 「本机能画的列表 + 对齐的分类条」纯函数（2026-10-18 从 `EmojiPanel` 拆出，500 行门禁）。过滤与 `start`/`count` 重算必须同一函数 |
| `KaomojiData.swift` | 颜文字数据（2026-10-18，**生成文件**）：390 条 / 7 类，源 `data/raw/kaomoji.tsv`，头部写了生成命令。Swift 常量，**不走 bundle 资源** |
| `PetEmojiTable.swift` | 「自有」12 形态的 label + 贴纸文件名（2026-10-18），与 `shared/pet/PetEmojiMap.kt` 的标签、`PetStickerAssets.kt` 的文件名逐条对应。**不含 emoji 字形**（自有不再提交文本） |
| `PetStickerImages.swift` | 「自有」12 张**小欧 PNG**（560×560，透明底）的 base64 内嵌 + `UIImage(data:)` 解码（2026-10-18）。**生成文件**，源 `shared/pet/stickers/*.png`，头部写了生成命令。（CI 已编译，未上机） |
| `PetStickerGifs.swift` | 「自有」12 张**小欧动画 GIF**（400×400、10 帧、透明底）的 base64 内嵌 + `CGImageSource` 解码为 `UIImage.animatedImage`（2026-10-19）。**生成文件**，源 `shared/pet/stickers-gif/`。（CI 已编译，未上机） |
| `PetStickerClipboard.swift` | 「自有」贴纸的落点（2026-10-19 改）：优先 `UIPasteboard.setItems` 写 `com.compuserve.gif` + `public.png`，无 GIF 才 `UIPasteboard.general.image`；触觉/读屏公告 + 面板内 `ToastLabel`。**剪贴板回退**（iOS 键盘扩展不能往宿主输入框插图片），不提交文本。（CI 已编译，未上机） |
| `KeyboardViewController.swift` | `UIInputViewController` 入口：生命周期、词库装载（luna/trad 启动装；笔画/五笔 2026-10-23 起按输入模式懒加载）、**软键盘**路由（数字层直提在 `KeyboardNumbers.swift`）、`textDocumentProxy`，外加外接键盘的两个入口 `pressesBegan/pressesEnded`（逻辑在下一行那个文件） |
| `KeyboardHardware.swift` | **外接键盘那一路**：`UIKey`/`UIPress` → 引擎键码、修饰位，以及**引擎之前**判掉的三个热键（`Ctrl+'` / `Ctrl+\` / `Shift+Space`）。不含触摸与布局 |
| `HostApp/OpiApp.swift` | 最小宿主 App（2026-10-20）：承载键盘扩展、显示启用步骤。`package-ios.sh` 用 `swiftc` 直编，无 storyboard；⚠️ 未上机 |
| `Info.plist` | 键盘扩展的 `NSExtension` 配置（**键名未核对**） |
| `README.md` | 本文件 |

⚠️ 为什么 `KeyboardLayout.swift` 拆成了三个文件：它到了 **543 行**，撞上本仓
「源码文件 500 行」的规矩。拆法按**概念**而不是按行数切齐：键的定义是编译期常量、
布局是视图树装配、符号面板是运行时数据 —— 本来就是三件事。
（`CLAUDE.md:12` 写的是「Keep files under 500 lines」，**没写适用范围**；
「只管源码、文档不受限」是 team-lead 的裁决 —— 本仓 `docs/superpowers/plans/` 下
三个 plan 文件是 2079 / 1698 / 1315 行。所以别拿这条去拆 README。）
搬移本身做了**声明集合比对**（没搬丢、没搬重、旧名零残留），见「实测记录」5d ——
**但那只证搬移，不证能编译。**

⚠️ **第二次拆分（2026-09-27，`KeyboardViewController.swift` → 加一个 `KeyboardHardware.swift`）：**
它到了 **478 行**。478 **是合规的**（<500），拆的理由不是违规而是**余量**：只剩 22 行，
而本仓被「一次全库格式化就把贴线文件顶破」咬过。
拆法是**软键盘 / 硬件键盘**这一刀（触摸与层 vs HID 键码与修饰位），行数 **478 → 318 + 214**。
两条**必须记住的副作用**：

1. **`pressesBegan`/`pressesEnded` 两个 `override` 故意留在主文件**，没跟着搬。
   覆写 ObjC 方法能否写在**跨文件**的扩展里，本机没有编译器可问 ——
   这是**未验证的取舍**（不是「已验证不能写」），故取最保守的写法。
2. 搬过去的扩展要用 `engine` / `layout` / `insert` / `refresh` / `modeLabel`，
   Swift 的 `private` **只跨「同文件的扩展」可见** ⇒ 这 5 个成员被放开成 internal。
   **不要为了整洁改回 `private`** —— 那会让 `KeyboardHardware.swift` 编译不过。
   该风险有一条能红的检查看着，见「实测记录」5e。

⚠️ **第三次拆分（2026-10-14，输入模式那一轮）：四个文件，两处搬移。**
先量后动：`OpiEngine.swift` **496 行**、`KeyboardLayout.swift` **462 行** —— 都只剩个位数余量，
而本轮要往两边各加几十行。所以：

| 动的东西 | 搬去哪 | 那一次的理由 |
|---|---|---|
| `letterRows()` / `numberRows()`（约 53 行） | `InputModes.swift` 的 `ModeKeyTables`（**多了个 `modeLabel` 入参**：原先是读实例状态） | 键位表是**数据**，且新模式的键位表也要放同一处 |
| `rebuildKeys()` 里的尺寸算式（约 26 行） | `ModeKeyRenderer.swift`（**触摸接线的 `attach` 仍留在 `KeyboardLayout`**，以闭包 `wire` 传入） | 算式与键位表是一对；顺带把 `InputModes.swift` 从 498 行压回 427 |
| 方案族 / 五笔族的包装（新增） | `OpiEngineScheme.swift` / `OpiEngineWubi.swift` | 照 Rust 的 `cabi_scheme.rs` / `cabi_wubi.rs` 族边界切 |

搬移的**校验只做了文本级**（符号名在新位置出现、旧位置零残留、`private` 没跨文件引用），
**没有**做完整声明集合比对（本轮没有独立的比对脚本，5d/5e 那两次的强度这里**没有复现**）——
如实记：**这只证「我搬了」，不证「搬对了、能编译」。**
行数实测（搬完）：`KeyboardLayout.swift` 492、`InputModes.swift` 427、`ModeKeyRenderer.swift` 85、
`KeyboardViewController.swift` 469、`KeyboardKeys.swift` 170 —— 全部 < 500。

---

## 2026-10-20 对齐 Android：顶部槽位 / 工具条 / 皮肤 / 键盘模式 / 关于

参照实现是当前 main 的 Android：`ime/ImeScreen.kt`（顶部槽位与键区）、
`ime/ImeToolbar.kt`（图标次序与面板）、`keyboard/SkinPanel.kt`、
`keyboard/Palette.kt`、`ime/AboutPanel.kt`、`settings/AboutSection.kt`。

### 改了什么

* **顶部 44pt 槽位**：候选栏与工具条同位置互斥。判据逐字对齐 Android：
  `candidatesShowable && !englishIdle`（有缓冲或有候选）显示候选栏，否则显示工具条；
  任何面板层恒显示工具条。键区锚在槽位下沿，切换时键位不跳。
* **工具条**（`KeyboardToolbar.swift`）：表情 / 皮肤 / 输入模式 / 键盘模式 / 齿轮（设置）/
  关于 / 隐藏「中」/ 收起键盘；齿轮在关于前（2026-10-22 用户裁决），其余次序对齐
  `ImeToolbar.kt`。SF Symbols 缺失时退文字，不静默丢按钮。
* **皮肤**（`KeyboardTheme.swift` + `KeyboardPanels.swift`）：12 款，色板 12 个角色
  逐值抄 `Palette.kt`；选中不关面板（Android 同）。优先级「长辈 > 暗光 > 皮肤」。
* **键盘模式**：繁体 / 单手关左右 / 暗光 / 长辈。单手只收窄键区到 0.76 并靠左/右
  （顶部槽位不收窄，Android 同）；长辈字号 ×1.18。皮肤与这些开关写进扩展自己的
  UserDefaults（没有设置 App，但重启键盘仍在）。
* **关于**：简介、版权、表情数据、三个地址、版本文案逐字对齐 Android；
  引擎没有版本出口，只报 `CFBundleShortVersionString`。
* **输入模式对齐**：9 键主区第一格改「分词」（缓冲非空才发 `'`），底行
  `[符][中/繁][123][英文][↵]`；14 键与笔画底行补「英文」独立入口（模式键只剩简繁后
  否则不可达）；数字层去掉模式键（Android `NumberPad` 没有）。
* **9/14/笔画模式键**：由三态循环改为 `.toggleTraditional`（只切简/繁）；
  26 键保留中→繁→英→中。

### 逐项对照

| 用户可见项 | Android | iOS（本轮后） |
|---|---|---|
| 顶部空闲槽位 | 工具条 | 工具条 |
| 有缓冲/候选 | 候选栏替换工具条 | 候选栏替换工具条 |
| 面板打开时 | 工具条 | 工具条 |
| 工具条入口 | 表情/皮肤/输入模式/键盘模式/关于/中/收起 | 表情/皮肤/输入模式/键盘模式/齿轮/关于/中/收起（齿轮仅 iOS，中键仅英文空闲） |
| 皮肤 | 12 款 + 样张，选中不关 | 12 款 + 样张，选中不关 |
| 键盘模式 | 繁体/单手/悬浮/游戏/暗光/长辈 | 繁体/单手/暗光/长辈；悬浮、游戏为禁用项 |
| 单手 | 键区 0.76 靠左/右 | 同 |
| 长辈 | 字号 ×1.18 + 高对比 | 同 |
| 关于 | 文案/地址/版权 | 同文案；地址先复制再尝试打开 |
| 9/14/笔画模式键 | 只切简繁 | 同（C ABI 清缓冲，见下） |
| 9 键第一格 | 分词 | 分词 |
| 14/笔画英文入口 | 独立英文键 | 同 |
| 输入模式记忆 | 有偏好存储 | **无**（每次启动沿用引擎当前方案） |

### 已知差异与限制（不伪造）

* **悬浮 / 游戏**：iOS 键盘扩展不能控制自己的窗口，面板里只放可见禁用项与说明。
* **工具条缺口**：没有宠物条（Android 需要 `petMood` 那套引擎状态，iOS 无对应出口）；
  表情入口在工具条与数字层，旧面板内部仍是系统色，只有底色跟随皮肤。
* **关于外链**：先写剪贴板再 `extensionContext?.open`；扩展不保证允许开 URL，
  打不开时至少地址已复制（面板内有同句提示）。
* **切简繁会清缓冲**：C ABI 只有 `opi_switch_mode`（清缓冲），没有 Android
  `switchLanguage` 的保缓冲出口 —— 打了一半的拼音会丢，不崩、不错提交。
* **输入模式不持久化**：本轮只存皮肤与键盘模式。
* **C ABI 缺口仍在**：无 `opi_candidate_readings`（9 键左列恒标点，不换拼音读数）、
  无待提交文本出口（换模式丢缓冲）、无引擎版本出口。
* **未验证**：本机无 UIKit/Apple SDK，**真机行为未验证**；Swift 编译已由 CI 的
  `apple.yml` 补齐（2026-10-20 run 39425977787 编过全部 `ios/*.swift`），但没有运行时测试。

---

## 实测记录（唯一经过验证的部分）

### 1. Rust 侧为 iOS 目标编译 —— **通过**

C ABI 在 iOS 两个目标上都过了类型检查。`cargo check` 不链接，所以 Linux 上不需要 Apple SDK。

```
$ rustup target add aarch64-apple-ios aarch64-apple-ios-sim
（exit 0）

$ cargo check -p opi_ffi --target aarch64-apple-ios
    Checking engine-core v1.0.13 (/home/wwwroot/bag/opi/crates/engine-core)
    Checking engine-data v1.0.13 (/home/wwwroot/bag/opi/crates/engine-data)
    Checking opi_ffi v1.0.13 (/home/wwwroot/bag/opi/crates/opi-ffi)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 6.87s
（exit 0）

$ cargo check -p opi_ffi --target aarch64-apple-ios-sim
    Checking opi_ffi v1.0.13 (/home/wwwroot/bag/opi/crates/opi-ffi)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 8.57s
（exit 0）
```

**这说明什么**：`opi-ffi` 及其依赖（`engine-core`、`engine-data`、`jni`、`serde_json` 等）
在 `aarch64-apple-ios` / `-ios-sim` 上**没有平台相关代码编译不过**。
**不说明什么**：没链接、没运行、没验证任何行为。

### 2. 静态库真的能产出，且是 arm64 Mach-O —— **通过**

（`AR_aarch64_apple_ios=ar` 是因为本机没有 Apple 工具链，让 rustc 用 GNU `ar`。）

```
$ AR_aarch64_apple_ios=ar cargo rustc -p opi_ffi --target aarch64-apple-ios \
      --release --crate-type staticlib --target-dir /tmp/opi_ios_v3
    Finished `release` profile [optimized] target(s) in 29.93s
（exit 0）

$ ls -la /tmp/opi_ios_v3/aarch64-apple-ios/release/libopi_ffi.a
-rw-rw-r-- 1 erik erik 6547520 9月27日 01:00 .../libopi_ffi.a

$ ar t ... | head -2
__.SYMDEF
opi_ffi-42e7b89bd5c359af.opi_ffi.562ff5d747b105b9-cgu.3.rcgu.o
$ ar t ... | wc -l          → 374

$ od -An -tx1 -N 16 <解出来的 .o>
 cf fa ed fe 0c 00 00 01 00 00 00 00 01 00 00 00
 └─ MH_MAGIC_64 (LE)  └─ CPU_TYPE_ARM64 (0x0100000C)

$ 逐个核对 cabi.rs 的 28 个 no_mangle 导出在 .a 里是否存在
  缺失: 0 / 28        （28 个全部命中，含 _opi_key_event / _opi_select_page）
```

即：**374 个成员、BSD 风格的 `__.SYMDEF` 索引、对象是 arm64 Mach-O、
C 符号带 Mach-O 的下划线前缀、28 个导出一个不少**。这不只是「编译过」，
是真的产出了一个长得像 iOS 静态库的文件。

**另核过一项：`cabi.rs` 的导出、`macos/OpiFFI.h` 的声明、`.a` 里的真实符号
三者各 28 个、两两差集为空**（本轮 Rust 侧仍在改，`opi_select_page` 就是这一轮加的
—— 头文件一度落后于 `cabi.rs`，现已对齐）。

> ⚠️ **上面这段已被 2026-09-27 推翻，原样留着当记录。** `cabi.rs` 现在是 **31** 个导出
> （新增 `opi_toggle_fullwidth` / `opi_fullwidth_state` / `opi_toggle_symbol`），
> 而 `macos/OpiFFI.h` **仍是 28 个声明**（指纹 `e3b37085…`、mtime `23:26:15` 未动）。
> 所以三者**不再相等**，差集就是那三个名字 —— 这是「声明头落后于 `cabi.rs`」**第三次**
> 出现。头文件归 `ffi-contract`，本节不动它；详见下面「全角 / 符号开关的出口」一节。
>
> ⚠️ **同日更晚再订正（2026-09-27）**：`ffi-contract` 已把 `macos/OpiFFI.h` 补齐，
> `cargo test -p opi_ffi --test c_abi_contract` = **14 passed / 0 failed**。
> ⇒ 上面那句「`macos/OpiFFI.h` **仍是 28 个声明**」**当时成立、现已不成立**。
> **「三次滞后」的历史仍然有效**（它记的是发生过什么），但**具体数字不要再抄** ——
> 判据是那道门禁。

#### ⚠️ 查符号时踩到的坑：Linux 上的 `nm` 读不了 Mach-O

第一次查符号数时得到的是 **0**，看着像「导出一个都没有」，实际是**工具的锅**：

```
$ nm --defined-only libopi_ffi.a | grep -c ' T _opi_'
0
$ nm --defined-only libopi_ffi.a 2>&1 | head -2
nm: __.SYMDEF: file format not recognized
nm: opi_ffi-...rcgu.o: file format not recognized
```

GNU binutils 的 `nm` **不认 Mach-O**，逐个成员报「file format not recognized」
后一个符号都不输出 —— 不加 `2>&1` 就会把这读成「符号缺失」。`go tool nm`
同样报 `unrecognized object file`。本机也没有 `llvm-nm` / `llvm-objdump`。

本轮用的是**自己写的一个 Mach-O 符号表解析脚本**（读 `LC_SYMTAB`，筛
`N_EXT | N_SECT`；临时脚本，未入库）：

```
$ python3 /tmp/macho_syms.py target/aarch64-apple-ios/release/libopi_ffi.a
CPU_TYPE 集合: {'0x100000c'}        ← CPU_TYPE_ARM64 | CPU_ARCH_ABI64
导出 opi_ 符号数: 28
   _opi_backspace  _opi_buffer  _opi_candidates  _opi_candidates_page  ...
```

**别只信 `nm` 的计数**：正确做法是「解析出符号表**再与 `grep -c 'no_mangle' cabi.rs`
对账**」—— 两个数不相等就说明方法有问题，而不是符号有问题。

**Mac 上不需要这么麻烦** —— 那边的 `nm` / `otool -L` 原生认 Mach-O。
记这一条是因为：在本机复现这套验证的人，**很容易被 `nm` 的 `0` 骗过去**
（一个缺失的符号和一个读不了的文件，在 `grep -c` 里长得一模一样）。

#### 复验时间戳（Rust 侧在并行改动，数字要对得上）

> ⚠️ 上面几段输出里的 `v1.0.13` 是**跑那些命令时**的工作区版本，不是当前版本
> （仓库已到 v1.0.15）。**记录照原样保留** —— 改成本轮的版本号就是把一份实测
> 记录改成没跑过的样子。要今天的新数字就重跑一遍。

Rust 侧由别的分身在同时改。本轮记录的数字全部来自 **01:00** 的重跑
（两个 `cargo check` 于 `01:00:12`–`01:00:13` 各 exit 0；`.a` 于 `01:00` 无缓存重建，
29.93s）。此前 00:51 的一次 `cargo rustc` 曾以 `E0624` 失败，原因是 `cabi.rs` 恰好在
那一分钟被写（`cabi.rs` mtime `00:51:56`、`api/mod.rs` `00:51:50`、
`router.rs` `00:51:48`）—— **是并行编辑撞上了半写的文件，不是代码本身编译不过**：
紧接着用同一命令重跑即 `Finished`（exit 0）。

**导出数这一晚变过三次：25 → 27 → 28。** 新增的是 `opi_candidates_page` /
`opi_page_count`（第 26、27 个）与 `opi_select_page`（第 28 个）。第 26、27 个落地时
`macos/OpiFFI.h` **落后过** —— 那时本目录的 Swift **不敢调**它们，只记录用法；
现在（28 个）头文件已对齐，Swift 也已真的调用。**`ios/OpiFFI.h` 是转发头，
所以每次都是自动跟上**，iOS 侧没有同步动作 —— 但「自动跟上」的前提是那个头也在
同一个仓库里，这也是当初不在这里重抄一份 C 声明的理由。

### 2b. 无缓存复验 —— **通过**

上面的 `cargo check` 会命中 cargo 缓存，不足以证明「当前源码」能过。
所以又用**全新的 target-dir**（`--target-dir /tmp/...`，零缓存）各跑了一遍，
依赖从零编译：

```
$ cargo check -p opi_ffi --target aarch64-apple-ios     --target-dir /tmp/opi_ios_fresh
    Checking jni-sys v0.4.1
    Checking engine-core v1.0.13 ...
    Checking engine-data v1.0.13 ...
    Checking opi_ffi v1.0.13 ...
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 11.17s   (exit 0)

$ cargo check -p opi_ffi --target aarch64-apple-ios-sim --target-dir /tmp/opi_ios_fresh
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 6.84s    (exit 0)
```

**但仍有未验证项**（Mac 上要确认）：
- 这个 `.a` 是 **GNU ar** 打的包，不是 Apple 的 `libtool`。
  索引名是 `__.SYMDEF`（不是 `__.SYMDEF SORTED`）—— 按 BSD 约定两者都合法，
  但**没有用 ld64 验过**。建议 Mac 上第一次就以 Xcode 自己产的为准。
- 只验过 device 目标；模拟器目标只跑了 `cargo check`，没产 `.a`。
- Intel Mac 的模拟器目标是 `x86_64-apple-ios`，本次**没装也没验**。

### 3. `Info.plist` 结构能解析 —— **仅限格式**

```
$ python3 -c "import plistlib; plistlib.load(open('ios/Info.plist','rb'))"
→ 解析 OK
```
这只证明 XML 和 plist 语法没问题。**键名对不对、值对不对，完全没验证** ——
本机没有 Apple SDK。Mac 上第一件事是 `plutil -lint` + 比对 Xcode 模板。

⚠️ **订正一条早先的说法**：本机**有** `/usr/bin/plutil`，但它是 **GNUstep** 的
（`dpkg -S` → `gnustep-base-runtime`），**不是 Apple 的**。它不但不能替代
`plutil -lint`，还会给出**假红**：

```
$ plutil -lint ios/Info.plist
Loading 'ios/Info.plist' - non-NSData data argument passed to method
（exit=1）
$ plutil                       # 不带参数
plutil: no files given.
```

「exit=1」在这里**不代表 plist 有问题** —— 是 GNUstep 的 plutil 读不了这个文件。
别把这条红当成 Info.plist 的缺陷（红色的另一种错法：红也可能红错）。

### 4. Swift 里的键码常量与 `keys.rs` 逐项比对 —— **通过**

`OpiEngine.swift` 的 `OpiKey` 是从 `crates/engine-core/src/keys.rs` 手抄的，
所以值得单独查一遍「抄漏了没有」。用一个临时脚本（解析两侧常量再比对，未入库）：

```
比对 22 项常量：一致 22，不一致 0
Rust 特殊键 12 个，与 ASCII 段重叠: 无
Swift 特殊键 12 个，与 ASCII 段重叠: 无
```

即：**22 个 `KEY_*` / `KEY_STATE_*` 常量与 `SPECIAL_BASE` 两边数值完全一致**，
且「特殊键码全在补充平面、与 ASCII 不相交」这条不变式在 Swift 侧同样成立
（这条不变式是 TSF 轨被真 bug 逼出来的，见 `keys.rs` 模块头）。

**这只证明常量抄对了，不证明 Swift 能编译。**

⚠️ 顺带记一条容易踩的：`keys.rs` 与 `router.rs` 在本轮**分了家** ——
**编码常量在 `keys.rs`，路由逻辑在 `router.rs`**（`KeyRouter` / `KeyAction` /
`ShiftState` / `PAGE_SIZE` 都还在 `router.rs`）。改常量改前者，改行为改后者。

**两者是同一张表，不是两张**：`router.rs:14` 是 `use crate::keys::*;`
（glob 导入），`router.rs` 里 `pub const KEY_` 数量为 0，所以
「以 router.rs 的常量为准」与「以 keys.rs 的常量为准」**指向同一组数值**。
接口冻结时口述的那张表若与此不符，以下面的实际值为准：

| 键 | 实际值（`keys.rs`，`router.rs` 经 glob 用同一份） |
|---|---|
| 空格 `KEY_SPACE` | `0x20` —— **可打印段，不是特殊键**。写成 `0x1_0020` 会落进非 ASCII 分支被直通，后果是**拼音打一半按空格不提交候选** |
| ⇧ `KEY_SHIFT` | `0x1_0083` |
| PageUp / PageDown | `0x1_0080` / `0x1_0081` |
| Delete `KEY_DELETE` | `0x1_0082` |

（`keys.rs` 内有测试 `assert_eq!(KEY_SPACE, 0x20)` 且断言它不在 `SPECIAL_KEYS` 里，
这个坑在上游已被钉住。）**本目录的 `OpiKey` 已按上述实际值写，并脚本比对过 22/22。**

#### 同类陷阱：模式表 `OpiMode` 与 `composer::Mode` 的**声明顺序不同**

`opi_mode()` / `opi_switch_mode()` 的 int 编码**不是** Rust 枚举的声明顺序：

| | 声明顺序 | **C ABI 实际编码**（`crates/opi-ffi/src/api/mod.rs` 的 `mode_to_int`） |
|---|---|---|
| Pinyin | 0 | 0 |
| Traditional | **1** | **4** |
| English | 2 | 1 |
| Number | 3 | 2 |
| Symbol | 4 | 3 |

若照声明顺序编号，繁体就会被编成 1。**这个坑真实发生过**：
`OpiMode` 曾漏掉 `traditional = 4`，于是 `opi_mode()` 返回 4 时
`OpiMode(rawValue:)` 得到 nil、再被 `?? .pinyin` 兜成拼音 ——
**繁体模式被静默显示成拼音**，不崩溃、不打日志，最难查的那种。

两处已按此修好：①`OpiMode` 每个 case **显式写死数值**（不依赖声明顺序推导）；
②`mode()` 的兜底**不静默**，遇到不认识的编码会 `NSLog` 报「两端模式表已漂移」。

⚠️ 另一处**上游注释漂移**（Rust 侧文档笔误，不影响行为）：
`cabi.rs` 里 `opi_switch_mode` 的注释写「0=Pinyin 1=English 2=Number 3=Symbol」，
**漏了 4=Traditional**；实际收 4。以 `mode_from_int` 为准，别照那句注释写。

#### 繁体模式的入口 —— **已写，CI 已编译、未上机**

（**订正**：本节早先写的是「键盘 UI **没有**进入繁体模式的入口」。现在有了。）

`KeyboardViewController.cycleMode()` 做三态循环 **中 → 繁 → 英 → 中**，
**逐字对齐 Android `ImeScreen.kt` 的 `toggleMode()`**（含前两跳先 `clear()`：

```kotlin
EngineMode.PINYIN      -> { controller.clear(); controller.switchMode(EngineMode.TRADITIONAL) }
EngineMode.TRADITIONAL -> { controller.clear(); controller.switchMode(EngineMode.ENGLISH) }
else                   -> controller.switchMode(EngineMode.PINYIN)
```

前两跳清缓冲是**必须的**：拼音打一半切走，残留缓冲会被下一个空格/回车意外提交。
模式键的键面字跟着模式走（`modeLabel(of:)` → 中/繁/英，对齐 Android `modeLabelOf`）。

引擎侧**没有**为此加什么东西：`opi_switch_mode(4)` 本来就走得通，缺的只是 UI 入口。

### 5. Swift 代码 —— **CI 已编译；本机只做文本级检查**

**本机一行都编不了（没有 swiftc）；编译由 CI 的 macOS runner 补上。别问「有没有 bug」，问就是「不知道」—— 从未上机运行。**
上面第 4 条只是「常量的**数值**抄对了」，与「代码能编译」是两件事。

本机**确实没有**编译器（`which swiftc xcodebuild` → exit 1，两个都找不到）。
所以本节列的都是**文本级**检查，看的是「名字对不对得上」，不是「能不能编」。

#### 5a. `cabi.rs` ↔ `macos/OpiFFI.h` 签名一致性 —— 当时 28/28，其后一度 31 vs 28，**现已补回一致**

比的是 **名称 + 元数 + 参数类型序列 + 返回类型**（不是只比名字）：

```
$ python3 /tmp/abi_parity.py
Rust 导出 = 28   头文件声明 = 28
名字差集 Rust−头: []
名字差集 头−Rust: []
签名不一致: 0
（exit=0）
```

被验的头文件指纹：`md5sum macos/OpiFFI.h` = `e3b3708547b0192b88281aec23fa4399`，
mtime `2026-09-27 23:26:15`。**该文件归另一个分身所有、正在被它改动** ——
上表的时效**只到上面那个 mtime**。它一改，本节就过期，请重跑。

> ⚠️ **已经过期了，就在同一天晚些时候**：`cabi.rs` 新增了三个导出，而这**三条原始输出
> 一个字都没改**（原文照留）。现在跑同一脚本得到的是 3 个名字的差集、`exit=1`
> —— 完整输出与**第二条独立证据**（`ffi-contract` 自己的门禁 `c_abi_contract.rs` 也是红的、
> 报同样 3 个名字）见下面「全角 / 符号开关的出口」一节。**别只读到本节就打住。**

⚠️ **这个检查器是我自己写的，本次任务里它先后报出 16 个、5 个、6 个、19 个
「不一致」，全部是它自己的 bug**（参数名没剥、`bool`/`_Bool` 映射不对称、
`const uint16_t *path` 里指针与名字粘连、`[a-z0-9_]` 与 UTF-8 相邻时的怪异行为）。
**「我的脚本说 0」比「编译器说 0」弱得多** —— 这条要连着上一段的哈希一起读。

#### 5b. Swift 侧没有调用未声明的出口 —— **通过**（本轮重验）

对 `ios/*.swift` + `macos/*.swift` 里出现的全部 `opi_*` 标识符逐个查表：

- **非注释行**里出现、却不在头文件声明的：**0 个**。
- 查不到的标识符**全部只出现在注释散文里**：
  `opi_fcitx5`（是 C++ **文件名** `crates/fcitx5-opi/cpp/opi_fcitx5.cpp`）。

**这条检查的经历值得记一笔，因为它变过一次含义**：

| 时间 | 非注释调用点 | 这条检查在证什么 |
|---|---|---|
| 头文件补齐**之前** | **0** | 「纯注释、零调用」—— 三个声明缺口今天不会造成编译错误；**谁先写调用点谁先把树弄红** |
| 头文件补齐**之后**（现在） | **3**（全在 `OpiEngine.swift`，就是那三个薄包装） | 调用点**有且仅有**这三个包装 → 路由层没有散落的直接 C 调用 |

```
$ python3 - <<'PY'   # 去 // 与 /* */ 后匹配 \bopi_toggle_symbol\s*\( 等
OpiEngine.swift:363  opi_toggle_fullwidth(
OpiEngine.swift:375  opi_fullwidth_state(
OpiEngine.swift:386  opi_toggle_symbol(
```

⚠️ **同一条命令，前后含义相反**：补齐前「0」是**好事**（不能调），补齐后「0」会是**坏事**
（说明包装白写了）。所以这条检查**不能只看数字，要看它当时该是什么** ——
和门禁里「一条红一条绿」那次是同一类陷阱（绿的那条只是覆盖范围不同）。

#### 5c. 括号/引号配平 —— **通过，但这条几乎不算证据**

用一个剥掉注释与字符串的临时脚本数 `()` `{}` `[]` 的净值，8 个 Swift 文件全为 `+0`。
**它只能发现「少了一个大括号」，发现不了任何语义错误**（少一个 `import`、
写错枚举成员名、类型不匹配，它一律看不见）。列在这里只是为了说明
「连这种检查都只有这一种」，**不要**把它当成绿灯。

#### 5d. `KeyboardLayout.swift` 拆分的**定义集合 ↔ 引用集合比对** —— **通过**（本轮补的）

5c 那条弱在「只数括号」。`KeyboardKeys.swift` 是从 `KeyboardLayout.swift`
里**机械搬出去的**（124 行），搬移最典型的失效是**搬丢一条**或**搬重一条** ——
两者都不一定破坏括号配平，所以 5c 看不见。补一条集合比对：

```
$ git show HEAD:ios/KeyboardLayout.swift > /tmp/kl_before.swift     # 拆分前 416 行
$ python3 /tmp/swift_decls.py                                       # 抽 类型/方法/枚举 case 名
类型/方法/枚举 case 条目： HEAD 单文件 = 32   拆分后 = 42
丢失 (HEAD计数, 现计数): {'case toggleLayer': (1,0), 'case toggleLanguage': (1,0),
                          'func setLetterLayer': (1,0)}
重复（拆分后同名 >1）  : {'func keyboardLayout': 5}
HEAD 里就重复的        : {'func keyboardLayout': 5}
```

三条「丢失」**全部是同一轮的改名**，不是搬丢（逐个核过）：

| HEAD | 现在 |
|---|---|
| `case toggleLayer` | `case setLayer(_ new: Layer)` + 新增 `enum Layer`（`.letters`/`.numbers`/`.symbols`） |
| `case toggleLanguage` | `case cycleMode` |
| `func setLetterLayer(_ letter: Bool)` | `func setLayer(_ new: Layer)` |

```
$ grep -rn "toggleLayer\|toggleLanguage\|setLetterLayer" ios/ macos/     # 旧名残留
残留计数 = 0
```

`func keyboardLayout` 出现 5 次**不是拆分引入的**：HEAD 里同样是 5 次
（不同层参数的重载），脚本把这一列一并打出来就是为了让这个区分**看得见**。

**引用侧**（上面比的是「定义」，这一半比「谁在引用」）。逐枚举抽 case 名，
再在剥掉注释与字符串的全树里数 `.name`：

```
$ python3 /tmp/swift_enumrefs.py
声明 case 名 = 15   全树 .xxx 引用去重 = 221 处名字
① 声明了但**全树零引用**（改名漏删 / 路由断掉）: 无
② 被引用但无枚举声明的名字 = 206 个（绝大多数是 UIKit/Foundation 成员）
```

② 那 206 个**不是发现，是噪声**（脚本只认 enum，所以我们的 `setLayer`/
`onPick`/`modeLabel` 这类 struct/class 成员也会落进去）。**但它恰好能证明脚本没瞎**：

```
$ .setLayer        = 3 次      ← 新名字：被引用了，且出现在 ② 的名单里（脚本对自家成员可见）
$ .setLetterLayer  = 0 次      ← 旧名字：零引用
$ .toggleLayer     = 0 次
$ .toggleLanguage  = 0 次
```

**「脚本看得见我们的成员」+「旧名为 0」两条一起读，才排得掉「脚本根本没看见」这个解释**
—— 同 `c_abi_contract.rs` 里那条 `parser_is_not_blind` 的思路。

**顺带补一条真能咬人的**：`KeyboardFunctionKey` 现在是 **6 个 case**
（`showLetters`/`showNumbers`/`showSymbols`/`cycleMode`/`nextInputMode`/`commitText`），
而 `KeyboardViewController.swift:205` 那个 `switch` 有 **6 个 arm、没有 `default`**
—— 少一个 arm 就是编译错误（Swift 的枚举穷尽性）。这条**是**靠人眼数的，
但它是有限且确定的：**加 case 时必须同时加 arm**。

##### 证据强度：能抓什么、抓不到什么

| | |
|---|---|
| ✅ **能抓** | 搬移**搬丢**一条定义；**搬重**一条（同名 >1）；改名后**旧名残留**在调用点；声明了却**全树无人引用**的 case（路由断掉/改名漏删）；加 case 没加 switch arm（靠人眼数，6 vs 6） |
| ❌ **抓不到** | **类型是否匹配**（`setLayer(.letters)` 传错枚举、`Int` 当 `Int32`）；**语义是否走样**（搬过去的方法体改了逻辑）；`UIKit` 用法对不对；`import` 少没少；**任何**只有编译器能判的东西 |
| ❌ **完全没碰** | 运行时行为、布局与约束、内存与 `OpiString` 释放次数 |

**所以这三条合起来是一个"搬移完整性"证明，不是"能编译"证明。**
它值钱的地方在于：`KeyboardKeys.swift` 是**本轮唯一一段我改了却没给它任何检查的代码**，
现在它有了 —— 而「搬移看起来不需要检查」正是它危险的原因（它会搬丢，且不弄坏括号配平）。

#### 5e. `KeyboardHardware.swift` 拆分的同类比对 + **一条能红的跨文件 `private` 检查**

第二次拆分（478 → 318 + 214）跑了同一套，另补一条 5d **没有**的检查 ——
因为这次搬移有一个 5d 没有的失效模式：**Swift 的 `private` 只跨「同文件的扩展」可见**，
搬到别的文件后，主文件里那些 `private` 成员会**看不见**。见②。

**① 声明集合 ↔ 引用集合（`swift_decls.py`，本轮改了判定口径）**

```
HEAD 单文件声明条目 = 27 (21 个名字)
拆分后多文件条目   = 35 (29 个名字)

丢失（HEAD 有、拆分后不够）: 无
跨文件重复（= 搬成了复制）  : 无
新增（拆分后才有）          : ['case toggleEnglish', 'case toggleFullwidth', 'case toggleSymbol',
                             'enum OpiHotkey', 'func cycleMode', 'func hotkey',
                             'func modeLabel', 'func performHotkey']
exit=0
```

「新增」那 8 条**不是这次搬移引入的**，是**本会话早先**加的热键代码（`git HEAD` 是本次会话之前的提交）。

⚠️ **口径改了，理由值得记**：原来的判定是「同一名字出现 >1 次就报重复」，
于是干净跑也永远红 —— `func keyboardLayout` 出现 5 次是**协议重载**（签名各不相同），
`var states` 出现 2 次是**两个局部变量**。**一个永远红的检查等于没有检查**（人人学会无视它）。
改判为**跨文件同名**才抓到真信号：「搬移」的典型事故是**搬成了复制**（两个文件各留一份 ⇒ 重复定义）。
配套两条：`extension X` 天然会出现在多个文件，排除；`var|let` 只认缩进 ≤4 的类体成员，避免再收局部变量。
**变异证明它仍会红**（把 `routeHardware` 复制一份留在主文件）：

```
跨文件重复（= 搬成了复制）  : {'func routeHardware': ['/tmp/mut_kvc.swift', 'ios/KeyboardHardware.swift']}
exit=1
```

**② 跨文件 `private` 泄漏检查（本轮新补 —— 这次拆分最要命的一条）**

搬过去的扩展要用 `engine` / `layout` / `insert` / `refresh` / `modeLabel`。
若我**漏放宽任何一条**，它仍是 `private`、跨文件不可见 ⇒ **编译不过**。
这条检查把「主文件里仍然 `private` 的名字」与「新文件里出现过的名字」求交：

```
$ python3 /tmp/leak_check.py ios/KeyboardViewController.swift ios/KeyboardHardware.swift
  主文件 private: ['applyFallback', 'cycleMode', 'dictionaryLoaded',
                   'heightConstraint', 'loadDictionaries', 'route']
  ❌ 被新文件引用（会编译不过）: 无
  exit=0
```

**变异证明**（把 `refresh` 改回 `private`，模拟「漏放宽一个成员」）：

```
  主文件 private: [..., 'loadDictionaries', 'refresh', 'route']
  ❌ 被新文件引用（会编译不过）: ['refresh']
  exit=1
```

**③ `OpiHotkey` 的定义集 ↔ 引用集（两个方向，搬移后重跑）**

枚举有 3 个 case，两个文件都是「生产 1 次、消费 1 次」，反查无未定义名：

```
toggleEnglish    return处=1  switch分支=1
toggleFullwidth  return处=1  switch分支=1
toggleSymbol     return处=1  switch分支=1
反向（.toggleX 未定义）: （空）
```

**变异证明**（把 macos 的 `case .toggleSymbol:` 改名，行数不变）：正向报「switch 分支 =0」、
反向报「`.toggleSymboX` 未定义」—— **两个方向都会红**：漏分支 = 生产了没人消费，写错名 = 消费了没人生产。

**④ 括号配平（同 5c，弱）**：`KeyboardHardware.swift` 25/25 · 29/29；
`KeyboardViewController.swift` 38/38 · 89/89；`macos/InputController.swift` 45/45 · 75/75。

##### 证据强度：能抓什么、抓不到什么

| | |
|---|---|
| ✅ **能抓**（且每条都有变异证明） | 搬移**搬丢**；搬成**复制**（跨文件同名）；**漏放宽 `private`**（跨文件引用不可见成员）；热键枚举**漏 switch 分支**或**名字打错** |
| ❌ **抓不到** | **类型**对不对（`UInt32` 写成 `UInt`、`Set<UIPress>` 参数写错）；**访问级别放过头**（我把 `refresh` 放成 internal，脚本不会说「其实可以更窄」）；`import UIKit` 少没少；**任何**只有编译器能判的东西 |
| ❌ **完全没碰** | 运行时行为、热键在真键盘上是否命中、autorepeat 的真实表现 |

⚠️ ②③ 的价值**恰恰在于它们是缺陷驱动、且能红的** —— 5c 那种「形状检查」永远是绿的，
而这三条都是「不这么写就一定红」。但它们**全部是文本级**：**没有一条碰得到 Swift 的语义。**

---

#### 本机**做不到**的（Mac 上必须逐条做）

| 做不了的事 | 为什么 |
|---|---|
| `swiftc` 编译任何一个 `.swift` | 本机没装 Swift 工具链 |
| `xcodebuild` / 建 target | 没有 Xcode |
| `import UIKit` / `import InputMethodKit` | 没有 Apple SDK，import 就断 |
| 链接 `libopi_ffi.a`（ld64） | 没有 Apple 链接器；.a 是 GNU `ar` 打的 |
| `plutil -lint Info.plist` | 本机只有 GNUstep 的 plutil（且会给假红，见第 3 条） |
| 真机 / 模拟器上装这个键盘 | 同上，全链路都没有 |
| 无障碍（VoiceOver）实际读数 | 需要真机 |
| 符号面板在真实键盘高度下是否放得下 | 需要真机；行高 40pt、键盘高 264 都还是拍的值 |

**所以：本目录里的 Swift 代码，从「能不能编译」到「行为对不对」，
没有一项在本机被验证过。** 它们是**更精确的起点 + 契约**，不是「做好的端」。

---

## 构建集成：Rust 静态库怎么来

iOS 需要的是**静态库**（`.a`），而 `crates/opi-ffi/Cargo.toml` 现在写的是：

```toml
[lib]
crate-type = ["cdylib", "lib"]      # ← 没有 staticlib
```

所以有两条路：

**路子 A（推荐，一行改动）**：给 crate-type 加 `staticlib`。

```toml
crate-type = ["cdylib", "lib", "staticlib"]
```
之后 `cargo build -p opi_ffi --release --target aarch64-apple-ios` 直接产出
`libopi_ffi.a`，跟 Xcode 的 script phase 好配合。
⚠️ 这一行**我没有改** —— 它在本任务范围（只新建 `ios/`）之外，且会影响
Android 侧的构建产物。请由负责构建的人确认后再加。

**路子 B（不改 Cargo.toml，本轮实测用的就是这个）**：
```
AR_aarch64_apple_ios=ar cargo rustc -p opi_ffi --target aarch64-apple-ios \
    --release --crate-type staticlib
```
在 Mac 上不需要 `AR_...` 那一段（那里有真的 `ar`）。

### 三个 slice 与 XCFramework

键盘扩展要能在**真机**和**模拟器**上跑，需要两个 slice：

| 用途 | target |
|------|--------|
| 真机（arm64） | `aarch64-apple-ios` |
| Apple Silicon 模拟器 | `aarch64-apple-ios-sim` |
| Intel 模拟器 | `x86_64-apple-ios` |

然后把它们合成一个 XCFramework（`xcodebuild -create-xcframework`，只能在 macOS 上跑）：
```
xcodebuild -create-xcframework \
  -library target/aarch64-apple-ios/release/libopi_ffi.a \
  -library target/aarch64-apple-ios-sim/release/libopi_ffi.a \
  -output OpiFFI.xcframework
```
⚠️ 上面这条命令是**凭记忆写的**，本机无法执行。Mac 上以 `xcodebuild -help` 为准。

### 词库文件

宿主 App / 扩展的 bundle 里要放词库，和 Android 放 `assets/` 同一思路：

| 文件 | 来源 | 必需? |
|------|------|-------|
| `luna.opid`（约 1.7 MB） | `data/generated/luna.opid` | 是 |
| `trad.opid`（约 2.6 MB） | `data/generated/trad.opid` | 否（失败则繁体模式回退简体库） |
| `stroke.opid`（约 5.4 MB） | `data/generated/stroke.opid` | 否（2026-10-14 加：笔画键盘用；失败则该方案无候选） |
| `wubi86.opid`（约 3.2 MB） | `data/generated/wubi86.opid` | 否（2026-10-14 加：五笔用；只装**一张**，86/98 二选一） |
| `wubi98.opid` | `data/generated/wubi98.opid` | 否（本轮**没接** —— 本端没有偏好存储，恒装 86） |
| `rare_index.tsv`（1.1 MB） | `android/app/src/main/assets/rare_index.tsv` | 是（2026-10-20 起 `package-ios.sh` 拷进 appex；缺文件则打包硬失败） |
| `fallback.opid` | `data/generated/fallback.opid` | 不用放 —— 内置回退词库已编译进二进制 |

`KeyboardViewController.loadDictionaries()` 用 `Bundle.main.path(forResource:ofType:)` 找；
**扩展的 `Bundle.main` 是扩展自己**，不是宿主 App。找不到时退化为内置回退词库并提示。

2026-10-20 起，unsigned IPA 这条路（`scripts/apple/package-ios.sh`）会把上面五个文件
（`luna` / `trad` / `stroke` / `wubi86` / `rare_index`）从 `android/app/src/main/assets/`
拷进 appex 根目录 —— 缺任何一个都会打包硬失败。**Xcode 工程集成这条路仍没有**构建步骤
（工程还没进仓）；那时要手动把文件加进扩展 target 的 Copy Bundle Resources。
文件名必须与源文件**逐字相同**（`stroke.opid` / `wubi86.opid` /
`rare_index.tsv`）—— 改了名这里找不到：`.opid` 没有报错、只是「那个方案没有候选」，
生僻字面板则显示「索引未打包」提示。
三条失败语义与 Android `EngineLoader` 相同：缺文件 / 装载 false → 只降级那一个方案，
不碰已装好的 luna/trad。

⚠️ 目录里现有的 `android/rust_builder/ios/`（cargokit 残留：`Classes/dummy_file.c`
+ `rust_lib_app.podspec`）是 Flutter/cargokit 的产物，指向 `crates/opi-ffi`。
本目录**没有**复用它 —— 那条路要把 cargokit 的 Dart 构建工具也带上，
而 iOS 侧现在只需要一个 `.a`。要不要走 cargokit 由 Mac 上的人决定。

---

## Apple 平台限制清单

> **整节的每一行都是「我凭记忆写的，需核对」。** 本机查不了 Apple 文档，
> 也没有 SDK。请当作**检查清单**用，不要当作事实依据。
> 括号里标了我不确定的具体点。

### 部署与启用

1. **用户必须手动启用**：设置 → 通用 → 键盘 → 键盘 → 添加新键盘 → 第三方键盘。
   扩展不能自己把自己启用（无法引导、无法弹窗）。
   （不确定：宿主 App 是否必须先被打开过一次才会出现在列表里 —— 我记的是「是」。）
2. **必须有宿主 App**：键盘扩展不能独立安装，必须内嵌在一个 App 的
   `PlugIns/` 里。（这条我很确定。）2026-10-20 起仓库提供最小宿主
   `HostApp/OpiApp.swift`，`package-ios.sh` 会把它与扩展一起装进 IPA。
3. **第三方键盘在密码框里默认不可用**，系统会强制用内置键盘。
   （不确定：`IsASCIICapable` 是否会影响这个行为 —— 我记的是「不影响，
   安全输入框一律用系统键盘」。）

### 完全访问（RequestsOpenAccess）与本项目「离线优先」的关系

4. `RequestsOpenAccess = true`（**2026-10-20 用户裁决，本草案现在选这个**）：
   - 自有贴纸要写 `UIPasteboard` 才能在宿主里粘贴；无完全访问时这一步会被系统拒绝。
   - 同时得到网络访问与宿主共享 App Group 容器；OPI 仍不联网，用户词仍只写扩展容器。
   - 用户会在设置里看到「完全访问」的隐私警告页，需手动允许 —— 不打开就只有文字输入。
5. 若改回 `= false`：用户词无法与宿主 App 同步，且自有贴纸只能复制失败（提示会出，
   宿主里没有图）。这是 iOS 的硬限制，不是回退逻辑能补的。
6. 完全访问下仍需逐条核：`UIDevice.playInputClick()` 按键音、`openURL`；
   剪贴板**读**也在完全访问放开后才可用（本项目只写不读）。

### 资源与运行时

7. **扩展有内存上限，超了会被系统杀**（表现为键盘突然消失/切回系统键盘）。
   具体数值我记不准（几十 MB 量级，随设备/系统版本变化），**必须实测**。
   - 有利因素：词库走 `mmap`（`engine-data` 依赖 `memmap2`），
     RSS 不会等于文件大小；`luna.opid` 1.7 MB / `trad.opid` 2.6 MB 本身不大。
   - 危险因素：`opi_export_user_words` / `opi_import_user_words` 是全量 JSON
     **字符串**，用户词表大时会在内存里留两份。做导入导出时要注意。
8. **键盘没有听写（dictation）**。系统键盘的麦克风按钮，第三方键盘拿不到。
9. **键盘不能盖住宿主界面**：只能提供 `inputView`（+ `inputAccessoryView`），
   不能弹自己的全屏 UI。（不确定：能否用 `present` 弹一个 `UIAlertController` ——
   我记的是「基本不行」。）
10. **键盘高度由扩展自己给**。本草案在 `viewWillAppear` 里写死 264pt
    （`priority = .defaultHigh`）。真机上要按实际内容算，且要处理旋转。
11. **`UIApplication.shared` 不可用**（扩展里拿不到），别写。
12. **首次加载慢**：系统会在需要时才加载扩展进程，冷启动有可感延迟。
    别在 `viewDidLoad` 里做重活（本草案只装词库 + 建 UI）。
    （不确定：系统预加载策略，我记的是「会缓存一段时间，闲置后回收」。）
13. **地球键要自己提供**：自定义键盘不会自动获得系统的地球键。
    2026-10-21 起每种键面（9/大9/14/26/笔画、数字层）**左下角**各有一枚 🌐 →
    `advanceToNextInputMode()`；中/英与简繁键不走它。26 键原先最右那枚已移走，避免误触。
    （不确定：`needsInputModeSwitchKey` 为 false 时是否该隐藏 —— 我按「始终显示」写。）

### 无障碍

14. **每个键都要有 `accessibilityLabel`**（尤其 ⇧ / ⌫ / 回车 / 🌐 这类符号键），
    否则 VoiceOver 读不出来。**本草案没做** —— 这是已知缺口，不是疏漏。
    （不确定：iOS 会不会从 `UIButton.title` 自动推断出可读标签 ——
    即使会，符号键也需要显式标签。）

---

## 我最不确定的 API 用法

**这一节是给接手人最省时间的东西。** 因为无法编译，下面这些「我凭记忆写的」
地方在 Mac 上很可能要改。按不确定程度从高到低排。

### 1. `UIKey` / `UIKeyboardHIDUsage`（最不确定，改起来最费时）

`KeyboardViewController.swift` 的硬件键盘一节全靠记忆：

- `UIPress.key` 属性名、`UIKey.keyCode` 类型为 `UIKeyboardHIDUsage`
- 枚举成员名 —— ✅ **已按 Apple 公开文档逐个核对（本轮），只错了一个，已改**：
  `UIKeyboardHIDUsage` **没有** `.keyboardBackspace`，真名是
  **`.keyboardDeleteOrBackspace`**（HID 0x2A）。其余全部正确：
  `.keyboardDeleteForward` `.keyboardReturnOrEnter` `.keyboardTab` `.keyboardEscape`
  `.keyboardPageUp` `.keyboardPageDown` `.keyboardLeftShift` `.keyboardRightShift`
  `.keyboardUpArrow` `.keyboardDownArrow` `.keyboardLeftArrow` `.keyboardRightArrow`
  `.keyboardSpacebar`。
  ⚠️ 这一条**只是文档核对，不是编译验证** —— 不过 CI 的 `swiftc ios/*.swift` 已编过本文件，名字若错会当场报编译错误。
  顺带：成员名写错属**编译错误**（不是静默失效），所以这类错在 Mac 上第一轮编译
  就会全部暴露，改起来不费时。
- `UIKey.characters` / `UIKey.modifierFlags` 属性名（**仍未核对**）
- `override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?)`
  的签名（`UIPressesEvent?` 的 Optional 性）
- **HID usage 的语义**：USB HID Usage Tables 里 0x28=Return、0x29=Esc、0x2A=Backspace、
  0x2B=Tab、0x2C=Space、0x4B=PageUp、0x4C=DeleteForward、0x4E=PageDown、
  0x4F..0x52=方向键、0xE1/0xE5=左右 Shift —— 这套**数值**我比较有把握
  （是通用标准，不是 Apple 私有的），但**枚举成员名**把握不大。

**建议**：这一节先整个注释掉，让键盘在纯软键盘下跑通，再单独接硬件键盘。

### 2. `textWillChange` / `textDidChange` 的用法

我按「**系统回调，重写即可**」写（`textDidChange` 里调 `refresh()`）。
不确定的是：
- 两个方法的参数类型是 `UITextInput?` 还是别的
- **插入文本前后要不要主动调一次**通知宿主 —— 我**没有**主动调。
  若 Mac 上发现宿主 App 的文本状态不同步（撤销栈错乱、字数统计不动），
  这里是第一嫌疑点。

### 3. C 类型 → Swift 类型的导入

| C 声明 | Swift 里应该是什么 | 我的把握 |
|--------|-------------------|---------|
| `size_t` 参数（`opi_select` / `opi_candidates`） | 导入为 `Int`（我按这个写） | 中 —— 也可能是 `UInt`，改起来是编译错误级别的显式报错，好改 |
| `bool` 返回值（`opi_load` / `opi_load_trad` / `opi_learner_enabled`） | `Bool` | 高 |
| `OpiString.ptr`（`const uint16_t *`） | `UnsafePointer<UInt16>?` | 中 |
| `OpiKeyEventResult.action`（`int32_t`） | `Int32` | 高 |

### 4. `OpiString` 的持有与释放

契约在 `crates/opi-ffi/src/cabi.rs` 里写得很死，我按它实现了
`OpiEngine.takeString(_:)`（值先拷进 String，再 `defer` 释放）。
不确定的只有 Swift 侧的类型细节（上表），**所有权逻辑本身没有猜测成分** ——
这是本目录里我最有把握的一部分。

**容易漏的点**（已写进注释）：`opi_key_event` 返回的 `text` 字段**无论 action 取值都要释放**。
`action != 2` 时它是空句柄，`opi_ffi_free_string` 对空句柄是 no-op，
所以「无条件释放」是安全的、也是要求。

### 5. 约束与布局细节

- `UIScrollView` 的 `contentLayoutGuide` / `frameLayoutGuide` 写法
- 候选栏 `UIStackView` 嵌在 `UIScrollView` 里的约束（横向滚动常见的坑）
- 键宽比例约束：我用
  `b.width == row.width × frac + (-gaps × frac)` 让「各键之和 + 空隙 = 行宽」恰好成立。
  数学是对的，但**没跑过**，上机第一件事是看有没有约束冲突日志。
- `UIButton.contentEdgeInsets` 在 iOS 15 起废弃（换成 `UIButton.Configuration`）——
  能用，但会有废弃警告。
- 键盘背景推荐用 `UIInputView(style: .keyboard)` 承载（能拿到系统键盘外观），
  本草案用的是普通 `UIView` + `systemBackground`。

### 6. `Info.plist`

`NSExtensionAttributes` 的四个键名（`IsASCIICapable` / `PrefersRightToLeft` /
`PrimaryLanguage` / `RequestsOpenAccess`）、`CFBundlePackageType = XPC!`、
`NSExtensionPrincipalClass = $(PRODUCT_MODULE_NAME).KeyboardViewController`
**全部凭记忆**。

`@objc(KeyboardViewController)` 加模块前缀的拼法是这里最容易崩的地方 ——
**启动即崩先查这个**。

### 7. 桥接头

`ios/OpiFFI.h` 用 `#include "../macos/OpiFFI.h"` 跨目录引用。
- 编译期相对路径按**本文件所在目录**解析 —— 只在整个仓库一起 checkout 时成立。
- 不确定 Xcode 对 bridging header 里跨目录 `#include` 是否有额外限制。
- 更干净的做法：把声明头挪到中立的 `include/opi_ffi.h`，macOS / iOS 各自转发。
  这属于仓库结构调整，**本轮没做**（超出「只新建 ios/」的范围）。

---

### 属性设置（**未接**）

四个开关（学习 / 中文标点 / 模糊音 / 简拼）**引擎侧已支持**
（`Engine::set_learner` / `set_chinese_punct` / `set_fuzzy` / `set_jianpin`，默认全开；
门禁见 `crates/engine-core/tests/fuzzy_jianpin_switches.rs`），另两端各有配置面
（Linux = fcitx5 addon 配置 `opi_config.h` + Compose 设置窗；Windows =
`%LOCALAPPDATA%\opi\settings.ini` + 同一个设置窗）。

**C ABI 出口已落地**（2026-10-08：`opi_fuzzy_enabled` / `opi_set_fuzzy` /
`opi_jianpin_enabled` / `opi_set_jianpin`；学习与中文标点的四个出口更早就有）。
本端缺的是三件：**设置界面**（各端自己的设置页 / 首选项窗）、**落盘**
（iOS/macOS = `UserDefaults`，鸿蒙 = preferences）、**启动时把四个值套到引擎**
（对照 `tsf-opi/src/logic.rs` 的 `apply_settings` 与 fcitx5 的 `opi_config.h` +
`applyOpiSettings`）。

⚠️ **别新造第五个开关、别改语义**：真源是 `engine.rs` 的那四个 setter。

## 设计约定（改代码前先读）

### 1. Swift 要薄，逻辑在 Rust

键路由的唯一真源是 `crates/engine-core/src/router.rs`（经 `opi_key_event` 暴露）。
**不要**在 Swift 里加「哪个键干什么」的判断 —— 这张表已经被抄了三份
（fcitx5 / TSF / Android），router.rs 的模块头专门解释了为什么不能再抄。

Swift 侧只允许有两类「判断」：
- **键码映射**：平台键码 → `opi_key_event` 的 keyval 编码
  （`OpiKey`，与 `crates/engine-core/src/keys.rs` 的 `KEY_*` / `KEY_STATE_*` 逐条对应）。
  这部分**必须**在胶水层，`opi_key_event` 只认一种编码。
  ⚠️ 注意 `keys.rs` 与 `router.rs` 分家：**编码常量在 `keys.rs`，
  路由逻辑（`KeyRouter` / `KeyAction` / `ShiftState` / `PAGE_SIZE`）在 `router.rs`**。
  改常量改前者，改行为改后者。
- **fallback**：引擎说「这键我不管」（`action = 0`）时客户端做什么
  （`KeyFallback`）。Rust 判「管不管」，Swift 判「不管时怎么办」——
  后者是平台语义（软键盘上回车要自己 `insertText("\n")`，
  macOS 上是交给 TextView）。

### 2. 按下与抬起都要发

`keyEvent` 在 `didPress` 和 `didRelease` 里各调一次（抬起的 states 带
`stateReleased`）。原因写在 router.rs 里：可打印键「抬起按按下的结论回复」，
退格/回车「抬起与按下同判」；只发按下会让引擎的 ⇧ 状态机与键盘状态不完整。
抬起的返回**永远不会**是 commit，所以不会重复上屏。

### 3. 没接管的硬件键必须交回系统

`pressesBegan` 里若引擎返回 `.passThrough`，那个 `UIPress` 必须传给
`super.pressesBegan`，否则宿主 App 收不到方向键 / ⌘ 组合键 ——
用户的键盘就像坏了一样。软键盘则走 `KeyFallback`（没有「系统」可交）。

### 4. Swift 侧不要拦修饰键，直接送进来

`router.rs:239` 的直通掩码是 `KEY_STATE_CTRL | KEY_STATE_ALT | KEY_STATE_META`，
**META 已在里面**。所以 Swift 侧**不需要**自己判断「Command 按下了要放行」——
`modifierStates(_:)` 只负责把 `UIKeyModifierFlags` 翻成位，剩下交给引擎。
Swift 侧若再拦一次，就是又抄了一份分流逻辑（而且很容易漏掉 ⌥ 或 ⌘ 中的一个）。

### 5. 不要静默失败

`opi_load` 返回 false 时 Rust 侧所有出口都会退化成空操作。
`KeyboardViewController` 因此有 `dictionaryLoaded` 标志，失败时候选栏显示
「词库未装载」并 `NSLog`。
（fcitx5 轨的教训：词库损坏时插件静默全失效，用户只看到「键盘没反应」。）

### 6. 宠物几何不在 Swift 里复制

项目宠物「小欧」的几何真源是 `docs/opi-pet.svg`；Android 与 Windows 候选窗共用
`shared/pet/OpiPet.kt` 这一份实现（本项目原则：各端 UI 不共享代码，但宠物是一张图）。
iOS 侧**故意没画**：候选栏空态（`KeyboardLayout.swift` 的 `updateCandidates`，
空数组直接 `return`）现在是一片空白。要接的话**别**新写一份 CoreGraphics 几何
—— 同一张图的第三份拷贝必然漂移。顺序照旧：先让 Swift 过编译器（见「在 Mac 上
第一件要做的事」），再谈接哪一份。

---

## 缺的出口：**已落地**（本节从「建议」更新为「现状」）

草案最初有四处**因为缺出口**而做了次优处理。四个出口**现已由 Rust 侧实现**
（`cabi.rs` 现为 **28** 个 `#[no_mangle]`，本轮已在 arm64 `.a` 里逐个核对过）：

```c
OpiString opi_candidates_page(void);   /* 当前页候选，JSON 文本数组；未装载 → [] */
uint32_t  opi_page(void);              /* 当前候选页（0 起，末页由路由钳制）；未装载 → 0 */
uint32_t  opi_page_count(void);        /* 候选总页数；无候选 → 0，未装载 → 0 */
OpiString opi_select_page(uint32_t k); /* 当前页第 k 个（页内索引，0 起）；越界/未装载 → 空串 */
int32_t   opi_shift_state(void);       /* 0=OFF 1=SINGLE 2=LOCK；未装载 → 0 */
```

五个都在 `catch_unwind` 内。注意 `opi_page` / `opi_page_count` / `opi_select_page` 的参数
与返回**都是 `uint32_t`**（`opi_page` 不是我最初建议的 `i32`），Swift 侧读出来是 `UInt32`
—— 所以**负数要在 Swift 侧先判掉**（见下）。
`opi_candidates_page` 与 `opi_candidates(limit)` 一样返回 `OpiString` 的 JSON 文本数组。

⚠️ **声明头落后过 `cabi.rs`**（**落后过几次本机核不出来**：`git log -- macos/OpiFFI.h`
只有**一个**提交态，中间那些滞后全发生在未提交的工作区里 —— 见下面那条订正）。
`ios/OpiFFI.h` 是**转发头**，
会自动跟上 —— 这正是当初不在这里重抄一份 C 声明的理由。**但转发也意味着：声明头补上之前，
这里调用新函数一律编译不过。**

> **订正（2026-09-28）**：本段原先写着「落后过两次（`opi_candidates_page`/`opi_page_count`
> 落地时 `macos/OpiFFI.h` **还停在 25 个声明**）… **现在第三次，还没补**：`cabi.rs` 到 31、
> 声明头仍 28」。**两句都作废，而且是两种不同的错**：
> 1. **「25」是错的，且错在「哪个文件」** —— `git log -- macos/OpiFFI.h` 显示它**只有一个
>    提交态**（`2dc1fa2`，**28 条**），从未到过 25。**25 是 `cabi.rs` 当时的导出数**
>    （`opi_candidates_page`/`opi_page_count` 是第 26、27 个），我把 **Rust 侧的计数
>    安到了头文件头上**。⚠️ 本仓已经栽过同一个坑（「18 个方法」实为 21，18 是**另一份文件**的数）。
> 2. **「第三次，还没补」已不成立** —— `ffi-contract` 已补齐，现测 `cabi.rs` 31 ↔
>    `OpiFFI.h` 31、名字差集双向为空、签名不一致 0（`abi_parity.py` exit 0）。
>
> ⇒ **判据：本节的数字一律以那道门禁与 `git log -- <文件>` 为准，不要抄这里的任何计数。**

**怎么用（四条，前三条**本草案已接线**，第四条仍留白）：**

1. ✅ **候选列表读 `opi_candidates_page()`，不自己按 8 切。**
   `refresh()` 现在调 `engine.candidatesPage()`，`OpiEngine` 里那个「取一批、
   自己按 8 切片」的 `candidates(limit:)` **已删除**。
   原写法就是出口文档点名的反模式：**页大小是引擎侧常量**（`router.rs` 的
   `PAGE_SIZE`），UI 再抄一份，引擎改一次就**静默错位**（高亮的页 ≠ 选词所在的页）。
2. ✅ **页码读 `opi_page()`，不本地累加。**
   `didRequestPage` 不再 `page += delta`，翻完页直接 `refresh()` 读引擎。
   **页码钳制在 `router.rs`**：到末页再按 PageDown 引擎会把页码钳在最后一页，
   本地累加正是漂移的来源。「共 N 页」用 `opi_page_count()`（**无候选是 0，不是 1**）。
3. ✅ **选词走 `opi_select_page(k)`（页内索引），不算全局下标。**
   这是最后消灭掉 `PAGE_SIZE` 副本的那一刀 —— 详见下一节。
4. ⬜ **⇧ 高亮读 `opi_shift_state()`** —— **半步已做，UI 仍未接**。
   两步里的 ① **已写**：`OpiEngine.shiftState() -> OpiShiftState`
   （`.off` / `.single` / `.lock`，与 C 的 0/1/2 一一对应，未装载 → `.off`）。
   ② **没做**：`KeyboardLayout` 里**仍然没有** ⇧ 高亮（那段注释已同步订正）。
   所以现状是「出口有了、包装有了、UI 没读」—— 也就仍然**没有会漂移的镜像**。
   ⇧ 的真源是 `KeyRouter::ShiftState` 三态（Off/Single/Lock），且引擎会在提交后
   **自动复位 Single**。注意它和 `opi_set_shift` **不是一回事**：后者打的是引擎侧
   shift 位，三态是前端状态、决定英文直传路径的大小写 —— 引擎位看不出来。
   接线时读 `shiftState()` 即可，**别**拿 `KeyButton.longPressFired` 推状态
   （那只是防「长按后又补一次 tap」的去抖标志，不是状态机）。

### `PAGE_SIZE` 副本是怎么被清掉的（记一笔，别再抄回来）

**曾经的问题**：`opi_select(index)` 收的是**全局**下标 ——
`api::select` 转发的是 `Engine::select`，而路由内部那个**页内**语义的
`Router::select`（自己 `page * PAGE_SIZE + index` 换算）当时是**私有**的、不在这条链上。
于是前端拿到的只有「当前页」，点第 `i` 个仍得自己算 `page * pageSize + i`
—— **`PAGE_SIZE` 在 UI 侧的第二份拷贝**；引擎改页大小，前端**静默选错候选**。

（当时查过 Android：`EngineController.kt` 的 `selectFromPage(i) = select(page * pageSize + i)`，
且它自己也有 `const val pageSize = 8` —— 说明这是**既有约定**，不是 iOS 单方面抄错。）

**现在**：`Router::select` 已 `pub`，注释写明「**页内换算只此一份**：数字选词、
回车提交与 `opi_select_page` 都走这里」，并新增了页内索引出口：

```c
OpiString opi_select_page(uint32_t k);  /* 当前页第 k 个；越界/未装载 → 空串 */
```

于是本目录**删掉了最后一处常量副本**：`OpiEngine.pageSize` 已不存在，
`KeyboardLayout.updateCandidates` 不再需要 `page` 参数（回调只传页内序号），
`KeyboardViewController` 也不再持有 `page` 状态。

⚠️ **负数是越界语义，不是「从末尾数」** —— 但 `UInt32(-1)` 在 Swift 里是
**运行时陷阱（直接崩）**，不像 C 那样回绕。所以 `selectPage(_:)` 里显式
`guard k >= 0 else { return "" }`；JNI 侧对同一场景也是「负索引按越界处理」。

顺序仍然是：**先在 Mac 上过编译，再接。**

### 已修：`api::select` / `input_space` / `clear` 绕过路由却没重置页码

`router.rs` 写死了契约：「绕过路由改引擎，**改完必须调用
`reset_page_if_buffer_changed`** —— 否则页码停在过期值上……」。

本轮先发现 `api::select` / `input_space` / `clear` 三个出口**没调**（`input_key` /
`backspace` 调了），而这三个都会改 buffer。**我当时判断「构造不出必然出错的时序」，
这个判断偏窄了** —— Rust 侧补上后给的症状是**纯显示层就能复现**的：

> `opi_select` 清空缓冲后 `opi_page()` 停在 1、而 `opi_page_count()` 变成 0
> → UI 显示「**第 2 页 / 共 0 页**」。

我当时的推理是「本草案的候选栏在候选为空时不绘制，所以看不出来」—— 那是**拿自己
草案的实现去替 ABI 契约开脱**，站不住：契约说页码必须对齐，与某个前端碰巧不画无关。
现在三处已补（`api/mod.rs` 的 `select`/`input_space`/`clear` 各自对齐页码），
本层 `select(index:)` 注释里那句「选完词别立刻信任 `page()`」**已随之撤掉**。

---

## 本轮补的功能面：符号面板（**已写，CI 已编译、未上机**）

### 加了什么

| 层 | 新增 | Android 侧的对应物（证据） |
|---|---|---|
| 桥 | `OpiEngine.symbolBlocks()` / `symbolsInBlock(id:)` / `searchSymbols(keyword:)` / `commonSymbols()` | `SymbolCatalog`（`android/.../keyboard/SymbolCatalog.kt`） |
| UI | `SymbolPanel.swift`（竖向滚动网格）+ 键盘第三层 `Layer.symbols` | `SymbolPanel.kt`（`@Composable fun SymbolPanel`）的网格 |
| 直提 | `KeyboardFunctionKey.commitText(String)` | `router::commitText`（Android 符号键绕过引擎） |
| 模式 | `cycleMode()`：中→繁→英→中 | `ImeScreen.kt` 的 `toggleMode()` |

### 三个必须记住的契约

1. **`opi_symbol_blocks()` 只回 common 块。** `Engine::symbol_blocks()` 走的是
   `symbols.common_blocks()`，非 common 块**根本不在这个列表里**——
   所以 JSON 里的 `common` 字段在该出口上**恒为 true**，别拿它当「全部块」用。
   当前数据表 `data/raw/symbol_blocks.tsv` 只有 id=1（CJK 符号）是 common，
   于是「常用」= **60 个**符号；`docs`/Android 若给出别的数字，那是另一套口径。

   ⚠️ **由此产生的实际后果，本目录如实记下（2026-09-28 复核）**：iOS 的符号面板
   **只有这一个块的条目** —— `KeyboardViewController.swift` 调的是
   `layout.setSymbols(engine.commonSymbols())`，而 `commonSymbols()` 只遍历
   `symbolBlocks()`（= common 块）。也就是说**非 common 块里的 emoji 等条目在 iOS 上
   够不到**，而这个缺口在 UI 上**没有症状**（面板照样有内容，只是少）。
   `searchSymbols(keyword:)`（包装 `opi_search_symbols`）**存在但零调用者** ——
   判据：`grep -rn 'searchSymbols' ios/ --include=*.swift` 只命中定义那**一行**
   （`OpiEngine.swift` 的 `func searchSymbols`）。⚠️ 别省掉 `--include`：本 README 里
   这几行也含该词，不带过滤会把「文档提到」当成「代码调用」。
   要接的话 Android 的 `SymbolCatalog` 是现成参考：它用 `opi_search_symbols("")`
   拿全部条目（契约 ③）。**别把「包装已写」读成「面板能拿到全部符号」。**

   ⚠️ **订正（2026-10-13）**：上面「零调用者」一句**对符号面板仍然成立、对整个目录已不成立** ——
   表情页（见下节）的搜索框接上了它：`grep -rn 'searchSymbols' --include=*.swift .`
   现在除了定义那一行（`OpiEngine.swift`）与若干**注释提及**之外，还命中
   `KeyboardViewController.runEmojiSearch` 里**唯一一处真正的调用**
   （`engine.searchSymbols(keyword: q)`）。**符号面板本身仍只用 common 块**
   （`commonSymbols()`），「非 common 块的条目在符号面板上够不到」这条**没变**；
   表情是**另开的一条数据通路**（`opi_emoji_symbols()`，OpenMoji 常用子集 689 条），
   不是把符号面板补全了。
2. **块 id 的类型在两端不一样。** Rust 侧是 `BlockId(pub u16)`（0..=65535），
   C ABI 的 `opi_symbols_in_block(int16_t)` 收**有符号** 16 位 —— 只能对齐到
   0..=32767。所以 Swift 侧按 `Int` 解码、**显式收窄并 NSLog 越界**，
   **不要**直接把 JSON 解成 `Int16`：那会在 id > 32767 时抛异常，
   而本层对解析失败的处理是「返回空数组」—— 后果是**符号面板整块空掉、没有任何日志**。
3. **`opi_search_symbols("")` 返回全部条目**，不是「什么都没搜到」。
   Android 的 `SymbolCatalog.all` 正是靠这个语义拿「全部」。

### 两条纪律

- **符号键直提，不过引擎**：引擎的标点表会把 `,` 改写成中文标点/全角
  （那是**文本**模式该做的事），而用户在符号面板上点的 `,` 就是要 `,`。
- **空结果不缓存**：`commonSymbols()` 每次开面板现取。空结果是「没拿到」
  而不是「真的没有」，缓存它会让面板从此永远空白 ——
  Android `SymbolCatalog` **真的踩过这个坑**（见 commit `00cfea4`
  「「常用」符号不是常用标点 + 空结果被永久缓存」）。本草案在 `SymbolPanel`
  里把空列表画成一行可见的「（符号库未就绪）」，不留白。
- **字形过滤不能把整库藏掉**（2026-10-21 报障）：`canRender` 先用
  `CTFontCreateForString` 取实际回退字体再判字形；若整批都被过滤，退回显示未过滤列表
  （只有引擎真的返回空才写「符号库未就绪」）。面板左上角 `‹ 返回` 走
  `.showLetters` → 当前模式键面。

---

## 表情页（2026-10-13 加，2026-10-18 改为 Android 同布局，2026-10-19 动图，2026-10-20 删字体/缺省隐藏自有，**CI 已编译、未上机**）

> ⚠️ 2026-10-13 那版在 2026-10-15 的 CI `apple.yml` iOS job 里**真编译过**（从未上机运行）。
> **2026-10-18 的布局改写（`EmojiPanel.swift` 重写 + `EmojiGridView` / `KaomojiData` /
> `PetEmojiTable`）与「自有贴纸三件」（`PetStickerImages` / `PetStickerClipboard` /
> `EmojiFilter`）尚未经过任何编译**：本机没有 swiftc，待下一次 CI apple.yml。
> **2026-10-19 又加** `PetStickerGifs.swift` / `PetEmojiFont.swift` 两个生成物并改了
> `EmojiGridView` / `KeyboardViewController`，同样未过 CI。
> **2026-10-20**：`PetEmojiFont.swift` 已删除（PUA 字体方案取消），并新增缺省隐藏的
> `showOwn`；这两处同样未过 CI。
> **订正（2026-10-20）**：run `39425977787`（739df45）已把当时全部 `ios/*.swift`
> （含上面这些改写与新增文件）真编过；以上「未过 CI」只描述各次提交当时的树状态。
> 下面每一条都只是「文本级一致」或「抄自哪份实现」，不是「跑过」。

### 加了什么

| 层 | 新增 | Android 侧的对应物（证据） |
|---|---|---|
| 桥 | `OpiEngine.emojiSymbols()` / `emojiGroups()` + `struct OpiEmojiGroup` | `SymbolApi.emojiSymbols()` / `emojiGroups()`（`SymbolCatalog.kt`） |
| UI | `EmojiPanel.swift`（顶部 `[‹ 返回][自有 \| Emoji \| 颜文字][🔍]` + 底部横滑分类条 + 两套工具条）+ 键盘第四层 `Layer.emoji` | `EmojiPanel.kt` 的 `EmojiTopBar` / `CategoryBar` |
| 网格 | `EmojiGridView.swift`（固定列数、文本行高 40 / 贴纸行高 64、滚动位置回调）；从 `EmojiPanel` 按 500 行门禁拆出 | `SymbolGrid` / `LazyVerticalGrid`（8 列 / 颜文字 3 列 / 自有 4 列） |
| 颜文字 | `KaomojiData.swift`（**生成**自 `data/raw/kaomoji.tsv`：390 条 / 7 类；Swift 常量，**不走 bundle 资源**） | `KaomojiCategories.kt`（解析口径逐条一致） |
| 自有 | `PetStickerGifs.swift`（**生成**：12 张 400×400 十帧动画 GIF 的 base64，源 `shared/pet/stickers-gif/`，缺失退回 `PetStickerImages.swift` 的 PNG）+ `PetEmojiTable.swift`（label + 文件名）+ `PetStickerClipboard.swift`（GIF/PNG 复制 + 面板内 toast）。点击**只复制到剪贴板，不提交文本** | `PetStickerAssets.kt`（文件名契约）/ `PetEmojiMap.kt`（标签与顺序）/ 桌面 `Painter` 渲染产物 |
| 入口 | 数字层功能行 `😊`（紧挨 `#+=`，`KeyboardFunctionKey.showEmoji`） | 工具栏的表情入口（`SymbolTab.Emoji`；iOS 只加了这一个入口） |
| 搜索 | 控制器 250ms 防抖 + trim（`runEmojiSearch`）；颜文字子页在面板内本地子串匹配；自有子页无搜索 | `ImeState.SEARCH_DEBOUNCE_MS` / `KaomojiCategories.flatten(...).filter` |
| 字形过滤 | `SymbolPanel.canRender` + `EmojiFilter.filterAndRegroup`（前缀存活表） | `SymbolCatalog.canRenderGlyph` / `emojiGroups` 的 `aliveUpTo` |

### 三条契约（照 Android 逐条核过）

1. **两个表情出口不经引擎单例。** 编译期静态表 —— `opi_load` 失败时其它出口都退化，
   它们照样返回全量（`cabi_symbols.rs` 头注 + `cabi_unloaded.rs` 的
   `emoji_groups_index_the_full_emoji_list` 两处都写明）。所以 `.showEmoji` 这一支
   **不看 `dictionaryLoaded`**、也不画「词库未装载」——表情不依赖词库。
   这也是全 ABI **仅有的**两个「未装载不退化」的查询出口，别照抄这个姿态去改别的出口。
2. **字形过滤与分类下标必须一起重算**（`EmojiFilter.filterAndRegroup` 一个函数同时返回
   两者；2026-10-18 从 `EmojiPanel` 拆出，逻辑未改）。`start` 是**过滤后**列表里的下标：过滤会摘掉若干条，原下标整体偏前 ——
   点分类是 `grid.scrollTo(start:)`，不重算就滚错组，而屏幕上看不出「这是错的」。
   两件事分成两个函数就给了「只调其中一个」的机会，那是静默错位。
   表拿不到时**原样返回不重算**（硬算会把所有 `start` 压成 0，比不显示分类更坏）。

   ⚠️ 这条重算的**承重前提**是分组连续覆盖全表（`start` 严格累加、无空洞），
   由两面钉子钉住：引擎侧 `crates/engine-core/tests/emoji_coverage.rs` 的
   `emoji_groups_cover_the_table_contiguously`，C ABI 侧
   `crates/opi-ffi/tests/cabi_unloaded.rs` 的 `emoji_groups_index_the_full_emoji_list`
   （后者还钉了「Σcount == 全量条数」与「多码位序列必须在」）。**改分组语义前先看这两条**：
   `EmojiGridView.scrollTo(start:)` 的偏移是 `start / columns × (行高 + 行距)`，空洞会让某个分类滚进别的组，
   而屏幕上看不出这是错的。
3. **空查询 = 回浏览内容，不是「搜到 0 条」**（Android 的内容分支是
   `searchActive && searchQuery.isNotEmpty()`）。所以进搜索态不发 FFI、空查询也不发
   ——`searchSymbols("")` 返回**全部**条目，发了是白捞全表。

### 2026-10-18 布局对齐（与 Android/桌面同日版）

- **顶部**只剩三件：`‹ 返回`、`自有 | Emoji | 颜文字` 三个 Tab、`🔍`；点搜索后换成
  `[‹ 返回][搜索框]`（同 `EmojiTopBar` 的两态）。分类条从顶部挪到**底部**，
  横滑放不下就滚（`groupScroll`）。
- **分类条 ↔ 网格双向**：点分类 → `grid.scrollTo(start:)` 滚到该组首项所在行；
  网格滚动 → `scrollViewDidScroll` → `onScroll` → `groupIndexOf(firstVisibleItemIndex)`
  反推高亮（取最后一个 `start <= index` 的组，同 `SymbolCatalog.groupIndexOf`）。
- **`自有` 是独立顶级子页**（用户裁决，不再混进 Emoji 分类）：4 列网格画 12 张
  **真实小欧动画**（`PetStickerGifs.swift` 的 base64 → `UIImage.animatedImage`；
  GIF 缺失时退回 `PetStickerImages.swift` 的静态 PNG），不算进引擎表情表、也没有
  `start` 偏移。Emoji 子页因此只剩引擎 9 组，索引与原表一致。自有页没有分类条、
  也没有 `🔍`；点击一格 = **复制 GIF（附 PNG）到系统剪贴板** + `ToastLabel` 提示
  「已复制，去粘贴」，**不提交任何文本**（`textDocumentProxy` 只能插字符串，插图片
  没有 IME API）。文件名/标签映射见 `PetEmojiTable.swift`：标签 = `PetEmojiMap.kt`、
  文件名 = `PetStickerAssets.kt`（SLEEPY / DEGRADED 不映射，它们是输入状态）。
- **剪贴板回退的诚实边界**：GIF 走 `UIPasteboard.setItems` 的 `com.compuserve.gif`
  口味，并同时附 `public.png`；键盘扩展写剪贴板需要「完全访问」，因此
  `Info.plist` 已改为 `RequestsOpenAccess=true`（2026-10-20），用户须在设置里手动
  允许，否则提示会出、宿主里粘不到图。未开完全访问时无法自动补一个粘贴 —— iOS 没有
  键盘扩展向宿主输入框插图片或触发粘贴的 API。触觉反馈在扩展里可能被系统忽略，
  可见提示不依赖它。
- **「自有」缺省隐藏**：`EmojiPanel.showOwn = false`，顶栏不建「自有」子页；
  iOS 没有设置页（Android/桌面各有「表情中显示自有」开关），要显示改这个常量并重编。
  点选贴纸的行为不变：只复制 GIF/PNG 到剪贴板，不提交文本。
- **颜文字**：数据由 `data/raw/kaomoji.tsv` 机械生成成 Swift 常量 `KaomojiData.rows`，
  **不假设 tsv 能进 bundle**（本仓没有 Xcode 工程，资源没有落点）。解析函数对照
  `KaomojiCategories.parse`：首次出现序合并、跳过空行/坏行、`start` 累加。
  tsv 改了要重跑 `KaomojiData.swift` 头部的生成命令。
- **搜索**：Emoji 子页仍走引擎 `searchSymbols` + `EmojiFilter.filterAndRegroup`；
  颜文字子页在 `KaomojiData.all` 上本地子串过滤（忽略大小写、保序去重），因为引擎
  搜索只认表情。控制器对两个子页都发了那次引擎搜索 —— 颜文字时是一次低频、无用的
  FFI 调用，没为它加分支。自有子页隐藏 🔍，切进自有会退出搜索并 `onSearch("")`
  （取消控制器里挂着的防抖）。

### 一处订正（**2026-10-13 轮动的唯一既有代码**）

`SymbolPanel.canRender` 的守卫原先是 `guard text.unicodeScalars.count > 1 else { return true }`
—— **判反了**（`b55e3b5` 引入，与它自己上一行的注释相反）。两头都错：单码位（正是
U+1FAEB 那种要判的）从不被过滤，多码位（VS16 形/键帽）反倒被拿去问「整串连字有没有
字形」→ 误判成没有 → 把整类藏掉。已订正为 `== 1`，与 Android 的
`codePointCount > 1 || hasGlyph` 逐字对齐。**CI 已编译**；真机行为仍待核实。

### 未做 / 未知数（如实记）

- **2026-10-18 的改写已由 CI 编译（run 39425977787），未上机**：本机仍无 swiftc。
  `EmojiGridView` 的「滚动偏移 ↔ 首个可见项」换算依赖显式行高（文本 40 / 贴纸 64）
  + 行距 6（不是内容自适应）；行高、列数（8 / 3 / 自有 4）都是照 Android 抄的数，
  真机手感未验。
- **`PetStickerImages.swift` / `PetStickerGifs.swift` 是生成物**：PNG 与 GIF 的 base64
  直接内嵌（本仓没有 Xcode 工程，资源没有落点，理由同 `KaomojiData`）。
  `shared/pet/stickers*/` 变了就要重跑生成器（`scripts/gen_pet_stickers.py` 会同时重写
  两份 Swift），否则 iOS 画的是旧图（没有自动对比门禁）。解码失败时 `StickerCell` 只露
  标签、`PetStickerClipboard.copy` 返回 false → toast「贴纸缺失」——不会静默画成 emoji 字形。
- **`KaomojiData.swift` 是生成物**：`data/raw/kaomoji.tsv` 改了就要重跑头部命令，
  否则 Swift 常量与 Android 会悄悄分叉（两面没有自动对比的门禁）。
- **搜索框在扩展里能不能输入，本机无法验证。** iOS 键盘扩展不能唤起系统键盘，
  Android 靠「IME 窗口内 TextField + 面板下方叠字母盘」解决，iOS 没有可直抄的等价机制。
  三种走向与处置写在 `EmojiPanel.setSearching` 的注释里（弹得出 → 就这样；不弹 →
  Gboard 式自喂，要动层机制；都不行 → 删掉 🔍 键，别留点了没反应的按钮）。
- Android 有而这里**故意没做**：最近使用一行；空结果的小欧宠物插画（iOS 无矢量绘制，
  「自有」贴纸除外 —— 那是预渲染 PNG，不是运行时矢量）。分类条的滚动跟随高亮**这轮已做**。
- **图片插入是剪贴板回退，不是直接上屏**：iOS 键盘扩展没有往宿主文本框插图片的 API。
  用户点自有格后要自己到宿主 App 粘贴。面板 toast 与读屏公告都写明了这一点；
  别把它当「已插入」去验收。
- **符号面板的入口曾是死胡同**（进去后没有回头路）——2026-10-21 已修：
  面板左上角 `‹ 返回` 走 `.showLetters` → 当前模式键面，与其他面板一致。

---

## 输入模式（2026-10-14 加，**已写，CI 已编译、未上机**）

把键盘草案接到引擎**已有的**输入模式上：九项菜单 + 三套新键面 + 生僻字面板 + 两个可选词库。
参照实现是 Android（`ime/InputMode.kt`、`keyboard/NineKeyKeyboard.kt`、`FourteenKeyKeyboard.kt`、
`StrokeKeyboard.kt`、`RarePanel.kt`、`ime/ImeToolbar.kt` 的 `InputModePanel`）——
**抄语义与键位，不抄 Kotlin 语法**。引擎侧真源：`scheme.rs`（方案整数码）、
`cabi_scheme.rs` / `cabi_wubi.rs`（出口契约）、`engine_wubi.rs`（旋钮值域）。

### 加了什么

| 面 | 位置 | 状态 |
|---|---|---|
| 九项输入模式枚举（含三轴映射） | `InputModes.swift` 的 `InputMode` | 已写 |
| 模式菜单（九 chip，选中即换） | `InputModePanel.swift` + `KeyboardLayout.buildModePanel()` | 已写。入口是**长按模式键**（Android 从工具条进，iOS 没有工具条） |
| 9 键键面（5 列：标点列 / 3×3 数字格 / ⌫·重输·空格列 + 底行） | `ModeKeyTables.nineKeyRows` | 已写。**左列恒为标点** —— see 缺口 |
| 14 键（`qw er ty ui op / as df gh jk l / zx cv bn m`，发首字母） | `ModeKeyTables.fourteenKeyRows` | 已写 |
| 大 9 键 | 同 9 键表，只差 `fontSize`（21→30） | 已写 |
| 笔画（`一丨丿丶乙` → `h/s/p/n/z`） | `ModeKeyTables.strokeRows` | 已写 |
| 生僻字面板（部首→笔画→字，8 列，直提） | `RarePanel.swift` | 已写；`rare_index.tsv` 由 `package-ios.sh` 打包（2026-10-20），真机读取未验证 |
| 选中模式的落地动作 | `InputModeApply.swift` 的 `applyInputMode` | 已写。**与 Android 有一处能力差异** —— see 缺口 |
| 笔画 / 五笔码表装载 | `KeyboardDictionaryLoader.swift` 的 `loadBundledDictionary(for:)`（2026-10-23 起懒加载） | 已写。文件不在 bundle 里，现状只打 NSLog |
| 方案族 / 五笔族包装 | `OpiEngineScheme.swift` / `OpiEngineWubi.swift` | 已写。**除 `setScheme`/`loadStroke`/`loadWubi` 外无调用方** |

三根轴分清楚（`InputMode.kt` 的头注就是这条，别混）：**方案**（`OpiScheme`：按键→字母类）、
**模式**（`OpiMode`：语言变体）、**输入模式**（UI：菜单里那一项）。大 9 键与拼音 9 键是
**同一引擎配置**；生僻字**不进引擎**（面板式）。

### ⚠️ 与 Android 的能力缺口（**不是「取舍」，是出口还没有**）

2026-10-14 对着 `crates/opi-ffi/src/*.rs` 与 `macos/OpiFFI.h` 逐条查过 —— 下面这些
**只在 JNI 面上有**，C ABI 没有对应出口。Apple 两平台因此在四处**做不到** Android 的事：

| 缺的出口 | Android 拿它做什么 | iOS 的现状 |
|---|---|---|
| `opi_candidate_readings`（JNI 有 `opijni_candidate_readings`） | 9 键**左列显示拼音读数**（`ni'hao`），点一行 = 钉读音 | 拿不到 ⇒ **9 键左列恒为标点列**（读数栏整条路不可达） |
| `opi_pin_reading`（JNI 独有） | 钉读音（候选收窄到一族，不确认） | 同上，无入口 |
| `opi_switch_language`（engine-core 与 JNI 有） | 中⇄繁切换**保留缓冲** | 无出口 ⇒ 只能 `switchMode`（那条会复位全角/⇧ 三态） |
| 「待提交文本」（无任何出口） | 换模式前 `commitPendingAsPinyin()` / `commitPendingBuffer()` | 无出口 ⇒ **换模式时未完成的缓冲丢掉**（见下） |
| 双拼布局**名字**表 | 设置页显示「自然码/微软/…」 | 两个 ABI 都没有名字出口 ⇒ iOS 只包了下标读数/写数（也没有设置界面） |

**结论（写死在 `applyInputMode` 的注释里，别改）**：换模式 = `setScheme`（**自己清缓冲**）
+ 必要时 `switchMode` + 换键面。**绝不**改成「把缓冲当文本直提」—— 9 键的缓冲是**数字**，
直提就是把 `644269` 打进输入框；Android 2026-10-11 修掉的正是这个 bug
（`EngineControllerComposing.pendingCommitText()`：NINE 方案**永不**回落到数字）。
要补齐得先在 `opi-ffi` 加出口（`opi_candidate_readings` + 一条 pending 出口），不是 UI 层能绕的。

另外一条**头文件文档漂移**（2026-10-14 实读）：`macos/OpiFFI.h` 的 `opi_set_scheme` 注释
写「0=全键盘 1=拼音9键 2=拼音14键 3=笔画 4=双拼，越界忽略」——**漏了 5=五笔**
（与 `opi_switch_mode` 漏 4=Traditional 同一类笔误）。行为以 `scheme.rs` 的 `code()` 为准。
**我没有改那个头文件**（本轮约定不动 ios/ 以外的文件）——留给 Mac 上的人。

### 回车一族与候选分档（2026-10-14 晚到的两条上下文）

**① 回车该做什么：判据已集中到引擎，iOS 走 `opi_key_event` ⇒ 已覆盖。**
`engine_core::Engine::enter_action()`（新文件 `engine_enter.rs`）是**唯一判据**：
非五笔 / 空缓冲 → `SelectFirst`（既有行为）；五笔读「回车行为」设置位 → `Clear`（缺省档）
或 `CommitRaw(缓冲原文)`。消费面当天实读：`router_edit_keys.rs::handle_enter`（**C ABI
键路由，iOS 的回车正是这条**）、`fcitx5-opi/input_method.rs`、`tsf-opi/logic_input_method.rs`
已接；**Android `KeyRouter.handleEnter` 实读仍是写死的 `select(0)`** —— 参照端这次落后
于 iOS，别照它现在的样子抄。

- iOS 的覆盖是**继承来的**、不是本轮新接的：`InputModes.swift` 那五个回车键都是
  `KeySpec(keyval: OpiKey.ret, fallback: .text("\n"))` → `KeyboardViewController.route`
  → `opi_key_event` → `KeyRouter::handle_enter`。硬件键盘同理（`KeyboardHardware.swift`
  的 `.keyboardReturnOrEnter → OpiKey.ret`）。
- **行为后果**：五笔缺省档 = 清空（常见输入法语义）⇒ 装了 `wubi86.opid`、选了「五笔」模式后，
  打一半按回车**不上屏、直接清掉**。本端没有设置界面 ⇒ 卡在缺省档，改不了。
- 独立出口 `opi_enter_action()`（`cabi_wubi.rs` / `macos/OpiFFI.h`）本端**故意不包**：
  iOS 没有第二条通道会问它（理由同 `opi_wubi_next_keys()`，见 `OpiEngineWubi.swift` 末尾）。

**② 候选分档（三档：常用单字 → 联想按拼音长度 → 生僻沉底）与 iOS 的关系：零。**
iOS **没有**任何测试或注释断言候选次序 —— 实读 grep 的结果是：候选相关注释只说「页内索引
0 起」「排序归引擎」，`KeyboardViewController.swift` 头注甚至明写「**不要**在这里加输入法
逻辑（拼音怎么切、候选怎么排…）」。候选栏只是 `opi_candidates_page()` 的显示层 ⇒ 引擎改
档位，iOS 自动跟随，**没有要改的旧断言**。唯一的「次序」断言在 `RarePanel.swift`：
`rare_index.tsv` 的**表序**（码点升序）= 显示序 —— 那是 TSV 自己的序，与引擎候选分档无关
（生僻字面板不进引擎）。

⚠️ 本小节两条都是**文本级实读**，时间戳 2026-10-14 23:20 前后；那几分钟里
`cabi_wubi.rs` / `macos/OpiFFI.h` / `router_edit_keys.rs` 都在被别的 agent 改
（mtime 是分钟级的），复核时**按符号名重读**，别按行号。

### 本机核不了的（Mac 上按这个次序查）

1. **先让它编译**（老规矩）。本轮最可能报错的点：`KeySpec` 的两个新字段与各调用点的
   实参顺序、`ModeCell`/`ModeRow` 的 switch 穷尽性、`KeyboardViewController` 那个
   **没有 `default`** 的 `didTapFunction` switch（加了四个 case，漏一个就是编译错误 —— 这是好事）。
2. **9 键/14 键的键位对着 `scheme.rs` 的 `key_class` 逐格核**：本端是**手抄**的，
   Android 那边有 `NineKeyLayoutTest`/`FourteenKeyLayoutTest` 钉着，本端**没有**门禁。
   14 键的发送键必须是字母对的首字母（`qw→q`）。
3. **布局约束**：`rowsStack` 由 `.fillEqually` 改成了 `.fill`，行高由
   `ModeKeyRenderer.render` 给（`行高 = stack 高 × 权重 − 行距分摊`）。
   要确认：26 键/14 键/笔画（行权全 1）与 9 键（主区 3 : 底行 1）都不出约束冲突的警告。
   **这一条是本轮最可能出问题的地方**（几何算式本机无法验算）。
4. **长按手势**：模式键现在带 `longPressFunction`，处理与 ⇧ 同款（按下不立即上报，
   抬手时若没长按才补发）。要确认：短按只切一次模式、长按只开菜单（各一次）。
5. **打包**：`stroke.opid` / `wubi86.opid` / `rare_index.tsv` 加进扩展 target 后，
   确认 `Bundle.main.path(forResource:ofType:)` 真找得到（找不到只有 NSLog，不崩）。
6. **外观**：9 键键面用的两行 label（`"2\nabc"`）在 `KeyButton` 里是 `numberOfLines = 0`；
   Android 是「字母大、数字小」两级字号，本端**两行同号**（差异如实记，不是漏抄）。
7. **回车语义（晚到的上下文，见上一小节）**：装上 `wubi86.opid`、菜单里选「五笔」，
   打两三个码后按回车 —— 按引擎缺省（清空档）**应当什么都不上屏、缓冲清掉**，
   而不是提交首候选。若上屏了，先查那条判据链（`router_edit_keys.rs::handle_enter`
   → `Engine::enter_action`）而不是先改 Swift：iOS 这边对本语义**一行代码都没写**。

### 未做 / 未知数（如实记）

- **生僻字面板的数据**：`rare_index.tsv` 在 `android/app/src/main/assets/`，2026-10-20 起
  `package-ios.sh` 会把它拷进 appex（缺文件则打包失败）；面板能否在真机上读到**仍未验证**。
  走 Xcode 集成时要把那份 TSV 加进扩展 target 的 Copy Bundle Resources，**名字别改**。
- **五笔 98**：本端没有偏好存储，恒装 86（Android 缺省也是 86）；98 要先有设置界面。
- **双拼布局 / 五笔五个旋钮**：只包了出口（`OpiEngineScheme`/`OpiEngineWubi`），**没有 UI**。
- **`opi_wubi_next_keys()` 故意没包**：iOS 没有编码提示条，包一个没有调用方的出口
  只会让下一个人以为有 UI 在用（理由写在 `OpiEngineWubi.swift` 末尾）。
- **无障碍**：新模式键面（9 键的数字+字母、笔画字形、生僻字格子）**都没有读屏名** ——
  Android 那边每个键都有 `contentDescription`（`nineKeySpoken` 等）。这是**已知缺口**，
  与 `KeyButton` 头注里那条是同一个。
- ~~**符号面板的返回死胡同**在新键面上照旧~~：2026-10-21 已修（面板自带 `‹ 返回`）。

---

## 全角 / 符号开关的出口：**已落地（Rust 31 / 头文件 31）**

> ⚠️ **订正（2026-10-08）**：下面是 2026-09-27 的**状态快照**，别把 31 当现值读。
> 那之后导出面又扩过两轮（最近一次：「属性设置」四个出口 `opi_set_fuzzy` /
> `opi_set_jianpin` / `opi_fuzzy_enabled` / `opi_jianpin_enabled`），且 `cabi.rs`
> 因 500 行门禁拆出了 `cabi_user_words.rs`（C ABI 门禁已改为读该模块**全部** `.rs`）。
> **当前条数与指纹一律以 `cargo test -p opi_ffi --test c_abi_contract` 的输出为准。**
>
> ⚠️ **再订正（2026-10-13）**：上面「最近一次 = 属性设置四个出口」也过期了 ——
> 表情两出口（`opi_emoji_symbols` / `opi_emoji_groups`）已落地，且与 `cabi.rs` 拆出
> `cabi_symbols.rs` 是同一轮（那个文件是这批**新签名的唯一真源**；`ios/OpiFFI.h`
> 是转发头，本目录按规矩没动它）。指纹与条数仍然**只认门禁输出**，本节不写数字。

### 状态（2026-09-27 尾，实测；**本节当天经历了「差 3 个 → 补齐」**）

| | 数量 | 证据 |
|---|---|---|
| `crates/opi-ffi/src/cabi.rs` 的 `#[unsafe(no_mangle)]` | **31** | `opi_toggle_fullwidth` / `opi_fullwidth_state` / `opi_toggle_symbol` 已在 |
| `macos/OpiFFI.h` 的声明 | **31** | 指纹 `98aa35de7343647fda15967fc42e1c23`、mtime `23:42:53`（**已补齐**） |

**曾经差 3 个**（头文件停在指纹 `e3b37085…` / mtime `23:26:15`，**第三次**出现本 README
记过的那个滞后模式：`opi_candidates_page`/`opi_page_count` 一次、`opi_select_page` 一次）。
当时的后果是硬性的：`ios/OpiFFI.h` 是转发头，**Swift 侧看不见这三个函数，调了就是编译不过**
—— 所以那段时间本目录是「纯注释、零调用」。**`ffi-contract` 补齐后此约束消失。**

现在跑：
```
$ python3 /tmp/abi_parity.py
Rust 导出 = 31   头文件声明 = 31
名字差集 Rust−头: []
名字差集 头−Rust: []
签名不一致: 0
exit=0
```
⚠️ **上面这段是"声明面对齐"的证明，不是"Swift 能调"的证明** ——
Swift 编译已由 CI 补上（见第 5 节），但调用链真正跑起来本机永远证明不了。

⚠️ 头文件归 `ffi-contract`，**我全程没改它**。

**两条独立证据给出同一组名字**（我写 `abi_parity.py` 之前它出过好几次假阳性，
所以这次特意找了第二条）：

```
$ python3 /tmp/abi_parity.py
Rust 导出 = 31   头文件声明 = 28
名字差集 Rust−头: ['opi_fullwidth_state', 'opi_toggle_fullwidth', 'opi_toggle_symbol']
签名不一致: 0                                     （exit=1）

$ cargo test -p opi_ffi --test c_abi_contract     # ffi-contract 自己的门禁，我只跑不改
test macos_header_matches_cabi ... FAILED
crates/opi-ffi/src/cabi.rs 与 macos/OpiFFI.h 漂移（共 3 条）：
  头文件缺少 Rust 导出 `opi_fullwidth_state`
  头文件缺少 Rust 导出 `opi_toggle_fullwidth`
  头文件缺少 Rust 导出 `opi_toggle_symbol`
test result: FAILED. 13 passed; 1 failed
```

⚠️ 同一跑里 `header_compiles_and_consumer_builds ... ok` **不是反证** ——
那个 `c_abi/consumer.c` 只调**已声明的那些**，所以它过得去；
它证的是「旧 28 个仍自洽」，不是「头文件没事」。**别只读这一行。**

### 三条契约（**违反了都是静默失效**，接线前必读）

⚠️ **先说证据强度：这三条契约的强度只有「注释」，没有任何机器检查。**
`crates/opi-ffi/tests/c_abi_contract.rs` 管的是**名字与签名**（集合相等 + 类型），
`tests/jni/mode.rs` 管的是**值编码**（`mode_to_int` ↔ Kotlin `EngineMode`）。
「调完必须重读」「不许自己推导映射」属于**调用方的时序/值契约**，
两处门禁都**看不见** —— 现有门禁全绿也不代表这三条被遵守了。
能钉住它的模板是 `tests/c_abi/consumer.c`（真链接真调用），
但**那要人先写进去**；在那之前，读到这里的人**只能靠自己遵守**。

1. **重读时机**：`opi_switch_mode` **与** `opi_toggle_symbol` 是仅有的两个
   「调用后必须重读 `opi_fullwidth_state()`」的出口。后者**内部调了 `switch_mode`**，
   而 `switch_mode` 无条件执行 `fullwidth = mode.default_fullwidth()`
   （`composer.rs:33`：`matches!(self, Mode::Pinyin | Mode::Traditional)`）
   —— Symbol 的默认是**半角**，所以**按一下符号键会把全角指示灯悄悄弄灭**。
   调完 `opi_toggle_symbol` 要重读的不止全角，是 **mode / buffer / candidates / fullwidth 四个**。
2. **客户端不许自己推导映射**：全角是否映射**不是 `(mode, fullwidth)` 的纯函数** ——
   `engine.rs:129` 写着撇号在拼音/繁体是**音节分隔符**（`xi'an`），**只有缓冲空时**
   才当引号。同一个键、同一个模式，结果随缓冲状态不同。所以**别写**
   「拼音 + 全角 + `'` ⇒ `‘`」这类推导，**一律把键交给引擎**。
   （`opi_fullwidth_state()` 是给**状态栏**用的，不是给你算映射的。）
3. **全角跨模式不粘**（已裁定的产品语义）：Pinyin/Traditional → 全角，
   English/Number/Symbol → 半角；**任何模式切换都重置**（含 `opi_toggle_symbol` 内部的）。
   硬理由：做成全局 sticky 会让拼音下开的全角带到英文模式 ⇒ `,` 变 `，` ⇒
   直接违背「英文/数字半角直通」。**这是引擎语义，不是实现层能补的。**

签名（`cabi.rs` 实际值，与 lead 给的形状一致）：

```c
bool      opi_toggle_fullwidth(void);  /* 返回切换后的新状态 */
bool      opi_fullwidth_state(void);   /* 读侧；未装载 → false */
OpiString opi_toggle_symbol(void);     /* 返回**待上屏的文本**，空句柄 = 无提交 */
```

⚠️ `opi_toggle_symbol` 返回的**不是「刚切出来的那个符号」**，是**切模式前那截缓冲的
待提交文本**（有候选→首候选；乱码如 `zzz`→清掉不上屏）。**空句柄可无条件 free。**

### 这两件事的键位其实**已经裁决了**（Rust 侧注释是旧的）

`Engine::toggle_symbol` 的文档注释说「**键位不在本层**（计划 B5 仍未定，TSF 侧还要动
`vk.rs` 的映射表）」，`fcitx5-opi/src/candidate.rs` 与 `tsf-opi/src/logic.rs` 也各有一句
「各端键位未定，B0 未裁决」。**但这三句注释与隔壁的代码不一致**：

- `crates/tsf-opi/src/vk.rs` 的 `mode_hotkey`：**Ctrl + `'`** → 切英文、
  **Ctrl + `\`** → 切 Symbol；`crates/fcitx5-opi/cpp/opi_fcitx5.cpp` 的
  `handleModeHotkey` 是**同一张表**（`FcitxKey_apostrophe` / `FcitxKey_backslash`）。
- `crates/fcitx5-opi/cpp/opi_fcitx5.cpp` 的 `handleFullwidthHotkey`：**Shift+Space**
  （那份注释还附了键位占用调查：`strings` 扫过 fcitx5 全部库，Shift+Space 没被占）。
  TSF 的 `fullwidth_hotkey` 同判。

**这不是我该改的**（`crates/**` 各有其主），只报告：**注释说「未裁决」，代码已经裁决了，
而且是两轨一致**。接手 iOS/macOS 硬件键盘的人照 `vk.rs` 那两张表接即可，
别照注释里的「未定」去自创键位。

⚠️ **接的时候还有一条必须知道的（否则静默失效）**：这三个热键**不能送进
`opi_key_event`**，必须在**客户端侧、调引擎之前**判掉 ——
`router.rs` 的 `key_event` 直通分支（`router.rs:245`）对 `CTRL|ALT|META` **在 `key_event` 最前面就 `PassThrough`**
（这是有意的：⌘A/⌘C 不能被吃进拼音缓冲），所以 `Ctrl+'`/`Ctrl+\` 送进去等于交回宿主 App，
**模式不动、也没有任何日志**；而 `Shift+Space` 的 SHIFT **不在**直通掩码里，会一路走到
`KEY_SPACE` 分支，又因为「空格分支不看 Shift 位」而变成**选首候选**。
桌面两轨正是这么做的（`tsf-opi/src/tsf.rs` 把 `mode_hotkey`/`fullwidth_hotkey`
判在引擎之前，注释写明「送进引擎就是普通空格，会被当成选首候选」）。
（`ios/KeyboardHardware.swift` 的硬件键盘一节已把这条写成注释；
**已按这条接线**：`hotkey(for:states:)` 判在 `routeHardware` 里、`engine.keyEvent` 之前，
`performHotkey(_:)` 执行。⚠️ 抬起也**认出来但只消费不执行** —— 只拦按下会给宿主一个
**没有 keydown 的 keyup**（桌面两轨都注了这条）。）

⚠️ **autorepeat 同判「认出来、但不执行」**（2026-09-27 裁决）。按住 `Shift+Space` 稍久一点，
系统会发重复 keyDown；让它们执行就会**反复切全角**，而用户的语义是「一次切换」。
**但不能简单地在判定函数里返回「不是热键」** —— 那一颗键会漏给 `keyEvent`，
而 `Shift+Space` 的 SHIFT 不在直通掩码里 ⇒ 会被当成**普通空格＝选首候选**，比反复切更坏。
所以 `hotkey(...)` **故意不过滤** repeat / 抬起，由**调用处**决定「消费但不动作」。

- macOS 侧这半句是**活代码**（`NSEvent.isARepeat`）。
- **iOS 侧这半句是预防性的**：`UIKeyModifierFlags` 里没有 repeat 位，
  `UIKey`/`UIPress` 上也没有别的来源（凭记忆，本机无从核对）。
  **不要为了「四轨对称」去编一个位出来** —— 全引擎只有一个消费者
  （`router.rs` 的 `handle_shift` 里那句 `let repeat = states & KEY_STATE_REPEAT != 0;`：按住 ⇧ 时不要反复切 shift 状态机），
  而 iOS 的 ⇧ 走的是**另一种**机制（软键盘长按 → `stateLongPressed` = Lock）。

> ### 🔲 **待 Mac 侧核实**：iOS 到底有没有 autorepeat 信号（2026-09-28）
>
> 上面那句「`UIKeyModifierFlags` 里没有 repeat 位」是**记忆级**证据，**不是核对级** ——
> 核它需要 Apple SDK，本机没有（team-lead 同样没有，所以这条**谁也替谁背不了书**）。
> 按它**写下的翻案条件**来：
>
> **翻案条件**：若 UIKit 其实**提供了** autorepeat 信号（`UIKey`/`UIPress` 上的任何成员、
> 或 `UIKeyModifierFlags` 的某个位），则
> 1. 「**不置 REPEAT**」这个结论**作废**；
> 2. `KeyboardHardware.swift` 里那句 `states & OpiKey.stateRepeat == 0` **从「预防性」变成活代码**；
> 3. 该信号的接入点是**唯一一处**：`modifierStates(_:)`（那里已写明「哪天真找到就加在这里，
>    别在调用处手搓一个位」）。
>
> 怎么核：在 Mac 上写三行探针 —— 按住 `Shift+Space` 不放，把每个 `UIPress` 的
> `type` / `key.modifierFlags.rawValue` / `key.keyCode` 打出来，看**第二次及以后**的
> 那几颗与第一次**有没有任何可区分的字段**。全等 ⇒ 没有信号，结论维持。
> **查到就回来改这一段**，别让「记忆级」在文档里冒充「已验证」。

⚠️ **另两轨不在本分身的域内**（`crates/**` 各有其主）。**接之前先 grep 这两个名字确认**，
别信任何一侧的转述 —— 下面是**判据与位置**，不是状态断言：

> ⚠️ **表里的 `crates/...` 路径是「写这一节时」的位置，不是承诺 —— 以符号名为准。**
> 2026-09-28 当场量到这件事的实况：`crates/tsf-opi/src/vk.rs` 先是 **520 行**（超 500，
> `ime-platform` 在拆），**几分钟后我复核时已是 222 行**（拆分落地），而三个符号
> **都还在 `vk.rs` 里、行号也没变**（`hotkey_should_act` :127、`mode_hotkey` :161、
> `fullwidth_hotkey` :209）。走掉的那 298 行是**测试模块** —— 搬到了
> `crates/tsf-opi/src/vk_tests.rs`（由 `vk.rs:221` 的 `#[path = …]` 引入，
> 与本目录已有的 7 个 `*_tests.rs` 同惯例），**不是**语义拆分。
> ⇒ **别照抄这里的路径或行号**（上面那三个行号也只是**那一次**的观察值），找符号用
> `grep -rn 'fn hotkey_should_act' crates/tsf-opi/`。这正是本节**只写「文件 + 符号」、
> 不写行号**的同一个理由，只不过「文件」这半边同样会漂。

| 轨 | 判定函数 | 「认领但不动作」写在哪 |
|---|---|---|
| TSF | `crates/tsf-opi/src/vk.rs` 的 `hotkey_should_act` | `states & (KEY_STATE_REPEAT \| KEY_STATE_RELEASED) == 0`；`tsf.rs` 的两个调用点各自先过它再动作 |
| fcitx5 | `crates/fcitx5-opi/cpp/opi_fcitx5.cpp` 的 `isRepeatEvent` | `!keyEvent.isRelease() && !isRepeatEvent(keyEvent)`（⚠️ 重复位取自 `keyEvent.rawKey()`，见那份文件里 `KeyState::Repeat` 的掩码说明） |
| iOS / macOS | `hotkey(...)` + 调用处 | 见本节上一段 |

> **2026-09-27 观察**：那时**四轨都已有这条**，而且是**同一个设计** ——
> 判定函数照常返回「是热键」（好让调用处**认领**这颗键），由调用处决定要不要动作。
> ⚠️ 但另两轨那两处当时在**别人的工作区里、未提交**（`git status` 里是 `M`，且
> `cargo fmt --check` 正报 `vk.rs` 的 import 折行未格式化 = 编辑途中），
> **所以上面这段是观察，不是承诺** —— 以 `grep` 结果为准。

⚠️ 上面这张表**故意不写行号**，改用「文件 + 符号」—— 这是团队约定（多分身并发下裸行号十分钟就漂），
**不是** `CLAUDE.md` 的成文规矩。
写这一节时当场量到漂移：`vk.rs` 的 `mode_hotkey` 从 `:139` 漂到 `:161`、
`fullwidth_hotkey` 从 `:185` 漂到 `:209`，`opi_fcitx5.cpp` 的 `handleModeHotkey`
从 `:232` 漂到 `:244`、`handleFullwidthHotkey` 从 `:285` 漂到 `:302`，
`tsf.rs` 那条「刷了是白推」的注释从 `:213` 漂到 `:227`。
**它们是并行分身在改的文件，行号十分钟就漂；函数名不会。**
（仍然准确的那几个 —— `router.rs:245`、`router.rs` 的 `handle_shift`、`engine.rs:228` ——
保留行号是因为那句就在原处，且旁边都写了符号名。）

### 本草案因此怎么做

- **`opi_toggle_symbol` 不是 `cycleMode()` 的替代品 —— 它俩是两件事。**
  `cycleMode()`（键面上的中/繁/英）走的是「离开拼音族先 `clear()`」，与 Android
  `ImeScreen.kt` 的 `toggleMode()` 对齐；而 `Engine::toggle_symbol`
  （`engine.rs:228`）第一句就是
  `let target = if mode == Mode::Symbol { Mode::Pinyin } else { Mode::Symbol };`
  —— 它是 **Pinyin ⇄ Symbol 的来回切**，对应的是热键 `Ctrl+\`，不是模式循环。
  ⚠️ 我一度在本 README 里把它写成 `cycleMode()` 的升级版，**那是错的**（读到 `engine.rs` 才发现）。
  两者唯一重叠的地方是**收尾缓冲**：`toggle_symbol` 有候选就提交首候选、乱码缓冲才丢弃，
  而 `clear()` 那条会**丢掉打了一半的拼音**（Android 也这样）。所以 `cycleMode()` 保持原样，
  `Ctrl+\` 走 `opi_toggle_symbol`。
- 全角开关现在**可以做了**（声明面已齐）。键位 `Shift+Space` 见上。
  注意读侧 `opi_fullwidth_state()` 的语义：**「未装载」与「已装载且半角」共用 `false`**，
  所以它**不是**在报错 —— 那时按键全部交系统，宿主拿到的本来就是半角。
  另外全角只影响标点，且**非中文模式是机械全角**：`.` → `．`(U+FF0E)，**不是** `。`(U+3002)。
- （`Mode::Symbol` 本身**到得了**：`opi_switch_mode(3)` 是通的。iOS 的符号面板是
  **数据驱动**的，压根不经模式，与 Android 同一条路。）

---

## 另一处已知的静默失败：`opi_switch_mode` 越界

`opi_switch_mode` 对越界值是**静默不动作**：`cabi.rs` 走 `mode_from_int(mode)`，
返 `None` 就什么都不做，而且**函数返回 `void`，调用方查不到失败**。症状是「切了模式
但界面毫无变化，且无任何日志」。

`OpiEngine.swift` 的 `switchMode(_:)` 收的是 `OpiMode` 枚举、被 `rawValue` 封死在
0..=4，**当前安全**。但**将来若从菜单/配置/持久化读进裸整数**（`Int32` /
`UserDefaults` / JSON），**必须先自校验再传**（macOS 侧已同样注明）。

---

## CI 建议

本仓库已有的 `ci.yml` 里已经有同构的先例（Windows 目标）：
```yaml
- name: cargo check -p tsf_opi (x86_64-pc-windows-msvc)
  run: cargo check -p tsf_opi --target x86_64-pc-windows-msvc
```
理由注释写的是「`cargo check` 不链接，所以 Linux 上无需 msvc 链接器即可跑通」。

**iOS 完全可以照抄这一条**（本轮已在 Linux 上实测通过）：
```yaml
- name: cargo check -p opi_ffi (iOS targets)
  run: |
    rustup target add aarch64-apple-ios aarch64-apple-ios-sim
    cargo check -p opi_ffi --target aarch64-apple-ios
    cargo check -p opi_ffi --target aarch64-apple-ios-sim
```
价值：有人在 Rust 侧改了 C ABI 或加了 `cfg` 分支时，**CI 会立刻发现
「iOS 目标编译不过」**，而不是等到 Mac 上才发现。
Swift 侧则**无法**进这个 CI（需要 macOS runner），只能靠人。

---

## 2026-10-24 v1.25.0 订正：键盘版式、9 键读数与自定义短语缺口

> 本块只记**工作区源码**的现状（设计留痕，不改上文）。iOS 这轮改动**尚未提交**，
> 因此没有被任何 CI 编译过；本机是 Linux、没有 UIKit，也**没有真机/模拟器运行**。
> 下面每一条都是读源码得到的，不要读成「已验证」。

- **9 / 14 / 26 键版式（参考图改版）**：
  - 9 键：3×3 主区，右上角按**格序**标 1–9（分词格也是 1；大 9 键不画角标），
    普通点击仍送 T9 数字 2–9。长按/上滑浮层 = 该键字母**字号递减** + 格序数字最后，
    **默认第一个小写字母**（`InputModes.digitKey` / `KeyboardTouch.openKeyPopup`；
    2027-01-02 改：原默认格序数字会在长按误放时输出数字）；分词格不弹层（真正空闲时点击仍打 `1`，有逐字待确认时不出数字）；
    大 9 键只是隐藏角标，浮层仍在。左列整列可竖滚（`ModeRow.scrollingColumn`，
    每格按下推迟到抬手，免得拖动滚成打字）；输入中若读数非空，整列换成读数浮层
    （`CandidateColumns.swift`），读数空时标点键原样露出。末格「自定义」打开常用
    符号选择器（`PunctuationPicker`，数据来自 `OpiEngine.commonSymbols()`）；
    已选符号点它直提、长按更换，结果存 `PunctuationPreference.custom`。
  - 14 键：前两行 `qw er ty ui op` / `as df gh jk l` 带 1–0 角标；第三行
    `⇧ zx(~) cv(!) bn(@) m(?) ⌫`；所有字母对带浮层
    `[大写对, 数字/符号, 小写对]`，**默认小写对**（`InputModes.fourteenPair` /
    `ModeKeySymbols.fourteenPair`）；底行 `符 123 ， 空格 。 中英 换行`。
  - 26 键：拼音 26 无独立数字行，键面大写，Q–P 右上角 1–0，A/Z 行上方符号提示；
    英文 26 有 0–9 独立数字行、键面小写；字母键浮层 `[大写, 符号, 小写]`、
    **默认小写**（`ModeKeyTables.letterRows` / `ModeKeySymbols.letterSpec`）。
    五笔键面同拼音 26，但第三行最左是「拼」（`selectInputMode(.pinyin26)` →
    `applyInputMode`），空格键面写「五笔」（`ModeKeyTables26.swift`）；字母键头顶显示
    该键字根（`ModeKeySymbols.wubiKeyRoots`，每键最多 4 个，无数字角标），纯五笔输入预览按主字根组合
    显示（`wubiRootsText`，混输保留原缓冲）。
- **9 键读数修复（不再显示按键数字）**：`KeyboardCandidates.refresh` 先取
  `displayBuffer`，空则取 `candidateReadings.first`，仍空**留空行**；不再回退
  数字缓冲（`hou` 显示 `468` 的那条）。退格/空格/回车的行为判定仍读 `buffer`，
  两个出口别合并。
- **自定义短语：没有 UI**：`ios/` 下没有任何 `*Phrase*` 文件。`OpiEngine.swift`
  只包了中文套的三个出口（`customPhrasesEnabled` / `exportCustomPhrases` /
  `setCustomPhrases`），**没有**英文套包装、没有设置页、也没有把
  `opi_custom_phrases*.json` 从沙箱读进引擎的代码。
  ⇒ 用户在 iOS 上配不了自定义短语；别把 Android / macOS 的入口读成 iOS 也有。
