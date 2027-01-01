// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

// 设置/关于页翻译表（从 I18n.ets 拆出守 500 行门禁；同步 shared/i18n/en-zh.tsv）。
export const I18N_TABLE_F: string = `
Input method not connected or reply timed out\t输入法未连接或应答超时
Unauthorized control request\t未授权控制请求
Clear request recorded: open apps clear memory the next time they regain focus (apps opened before the update must be reopened)\t已记录清除请求：已打开的应用重新聚焦后清除内存（更新前已打开的应用需重开）
%s should be [shortcut, phrase]\t%s应为 [字母, 短语]
%s format is invalid\t%s格式不对
%s shortcut and phrase must both be strings\t%s字母和短语都必须是字符串
%s shortcut cannot be empty\t%s字母不能为空
%s shortcut must contain English letters only\t%s字母只能是英文字母
%s shortcut is too long (maximum %s)\t%s字母过长（上限 %s 个）
%s phrase cannot be empty\t%s短语不能为空
Shortcuts limit reached (maximum %s)\t短语达到上限（最多 %s 条）
Entry %s: %s\t第 %s 条：%s
Line %s: %s\t第 %s 行：%s
Unexpected trailing content (at %s)\t多余内容（位置 %s）
Nesting too deep (maximum %s levels)\t嵌套过深（上限 %s 层）
Key must be a string (at %s)\t键必须是字符串（位置 %s）
Missing colon (at %s)\t缺少冒号（位置 %s）
Missing comma or } (at %s)\t缺少逗号或 }（位置 %s）
Missing comma or ] (at %s)\t缺少逗号或 ]（位置 %s）
Unclosed string\t字符串未闭合
Incomplete \\u escape\t\\u 转义不完整
Invalid \\u escape: %s\t\\u 转义非法：%s
Unknown escape \\%s\t未知转义 \\%s
Invalid number: %s\t非法数字：%s
Invalid value (at %s)\t非法值（位置 %s）
%s exited with code %s%s\t「%s」退出码 %s%s
「%s」timed out (no response for %ss)\t「%s」超时（无响应 %ss）
Cannot run %s: %s\t跑不了「%s」：%s
opi-ctl search exited with code %s%s\t「opi-ctl search」退出码 %s%s
opi-ctl search reply not understood (not a JSON string array): %s\t「opi-ctl search」应答看不懂（不是 JSON 文本数组）：%s
opi-ctl search timed out (no response for %ss)\t「opi-ctl search」超时（无响应 %ss）
Cannot run 「opi-ctl」: %s\t跑不了「opi-ctl」：%s
%s; direct injection also failed: %s\t%s；直注也失败：%s
Key injection may not reach the target window in a Wayland session\tWayland 会话下按键注入可能到不了目标窗口
Cannot connect to X display: native Wayland injection is not supported in this build (use X11/XWayland)\t连不上 X 显示：本版不支持 Wayland 原生注入（X11/XWayland 下可用）
X11 injection library missing: %s\t系统缺 X11 注入库：%s
Current keyboard layout has no such key (%s)\t当前键盘布局没有这个键（%s）
System rejected key injection (SendInput returned %s)\t系统拒绝了按键注入（SendInput 返回 %s）
Text injection is supported on Windows only\t仅 Windows 支持文字注入
System rejected text injection (SendInput returned %s/%s)\t系统拒绝了文字注入（SendInput 返回 %s/%s）
System does not support opening files automatically\t系统不支持自动打开文件
Cannot open file: %s\t打不开文件：%s
System does not support opening folders automatically\t系统不支持自动打开文件夹
Cannot open folder: %s\t打不开文件夹：%s
Missing a valid SHA-256\t缺少有效 SHA-256
cargo build --release -p opi-asr, or point OPI_ASR_LIB at the artifact.\tcargo build --release -p opi-asr，或用 OPI_ASR_LIB 指给产物。
%s: file does not exist\t%s: 文件不存在
%s depends on %s\t%s 依赖 %s
cargo build --release -p opi_ffi, or point OPI_FFI_LIB at the artifact.\tcargo build --release -p opi_ffi，或用 OPI_FFI_LIB 指给产物。
Cannot find own executable; cannot start the status bar\t找不到自身可执行文件，拉不起状态栏
Failed to start status bar: %s\t拉起状态栏失败：%s
Media key injection rejected (%s/2)\t媒体键注入被拒绝（%s/2）
Media key injection failed: %s\t媒体键注入失败：%s
Accepting a transfer requires a save folder\t接受传输需要保存目录
GIF has no usable frames\tGIF 没有可用的帧
Frame and delay counts do not match\t帧与 delay 数量不一致
No emoji data\t没有表情数据
No kaomoji available in this category\t该分类暂无可用颜文字
← Back\t← 返回
No matching kaomoji\t没有匹配的颜文字
Reading sticker image %s\t读取表情图片 %s
Reading sticker GIF %s\t读取表情 GIF %s
Sticker image missing (/pet/%s)\t小欧表情图片缺失（/pet/%s）
Copy failed: system clipboard unavailable\t复制失败：系统剪贴板不可用
Sticker pasted\t小欧表情已粘贴
Sticker copied; press Ctrl+V to paste manually: %s\t小欧表情已复制，请手动 Ctrl+V 粘贴：%s
Copy failed: %s (see status-bar crash log)\t复制失败：%s（详见状态栏崩溃日志）
Search symbols/emoji (pinyin or English)\t搜索符号/表情（拼音或英文）
Search symbols or emoji\t搜索符号或表情
Searching…\t搜索中…
Emoji page%s\t表情页%s
Back to symbols page\t返回符号页
Symbol category %s.%s%s\t符号类目 %s.%s%s
Category %s (%s items)%s\t分类 %s（%s 个）%s
The Wubi tables ship with the installer in two versions: 86 (old) and 98 (new).\t五笔码表随安装包分发，两套并存：86（老版本）与 98（新版本）。
The same key sequence maps to different characters in each version; pick the one you use. Config key WubiPlan\t同一串键在两边对应的字不同，选哪套用哪套。配置键名 WubiPlan
Pure Wubi: candidates come only from the Wubi table. Wubi + Pinyin (mixed): Wubi and Pinyin candidates share one row, and ambiguous key sequences are scored together. Config key WubiStyle\t纯五笔：候选只来自五笔码表。五笔拼音（混输）：码表候选与拼音候选并在一栏，两边都像的键串按同一套分数排。配置键名 WubiStyle
Applies only when style = “Wubi + Pinyin”: Direct letters = query both sides for the letter sequence; z key = treat the part starting with z as Pinyin (trade-off: with mixed + z-key, z codes cannot be typed). Config key WubiMixedEntry\t只在输入风格 =「五笔拼音」时管用：直接字母 = 字母串两边都查；z 键 = z 开头那段按拼音解（代价：混输 + z 键档下 z 码打不出来）。配置键名 WubiMixedEntry
Auto-commit when four codes are unique\t四码唯一自动上屏
When four codes are entered and only one candidate exists, commit it automatically (duplicate codes stay for you to choose); config key WubiAutoCommit\t打满四码且候选只有一个时自动上屏（同码多词不自动，留给你选）；配置键名 WubiAutoCommit
Return key (when buffer is not empty); config key WubiReturn\t回车键（缓冲非空时）；配置键名 WubiReturn
This version only stores the setting: return behavior takes effect once each client wires it up (until then Enter keeps existing behavior).\t本版只存这个设置：回车行为要等各端路由接上它才生效（接线前回车仍是各端既有行为）。
Number of candidates (max Wubi candidates shown in the row); config key WubiCandidateLimit\t候选个数（五笔候选一栏最多显示几个）；配置键名 WubiCandidateLimit
The input method reloads immediately after saving (Windows = control-plane reload; Linux = addon reload); if it is not running, changes apply on next start. Tables ship with the installer (the two files in data/generated/).\t设置保存后输入法立即重读（Windows = 控制面 reload；Linux = 重载 addon）；输入法没在跑时下次启动生效。码表随安装包分发（data/generated/ 的两张）。
On Windows, open apps clear memory the next time they regain focus; apps opened before the update must be reopened.\tWindows 上已打开的应用会在下次切回时清除内存；更新前已打开的应用需重开
All learned user words and the local cache will be cleared. This cannot be undone.\t将清空输入法学习到的用户词和本地缓存，且不可恢复。
On Windows, open apps clear learned memory the next time they regain focus;\tWindows 上已打开的应用会在下次切回时清除内存中的学习记录；
apps opened before the update must be reopened to clear it. Continue?\t更新前已打开的应用需重开后才会清除。确定吗？
User-word cache deletion failed (%s): %s\t用户词缓存删不掉（%s）：%s
Failed to write clear marker (%s): %s\t清除标记写不进（%s）：%s
Cleared all user words: local cache and learning memory\t已清空用户词：本地缓存与学习记忆
Cleared learning memory; %s\t已清空学习记忆；%s
Cleared local cache; learning memory not cleared (%s)\t已清本地缓存；学习记忆未清除（%s）
User words not cleared: %s; %s\t用户词未清除：%s；%s
Local cache cleared\t已清本地缓存
%s; open apps clear memory the next time they regain focus (apps opened before the update must be reopened)\t%s；已打开的应用下次切回时清除内存（更新前已打开的应用需重开）
Open apps must be closed and reopened (failed to write clear marker: %s)\t已打开的应用需关闭重开（清除标记写入失败：%s）
Cleared all user words: local cache and current app's learning memory; %s\t已清空用户词：本地缓存与当前应用的学习记忆；%s
Cleared current app's learning memory; %s; %s\t已清空当前应用的学习记忆；%s；%s
Cleared local cache; current app clears on next connection; %s\t已清本地缓存；当前应用下次连接时清除；%s
Clear request recorded; %s; %s\t已记录清除请求；%s；%s
Cleared local cache; learning memory not cleared (%s); %s\t已清本地缓存；学习记忆未清除（%s）；%s
User words not cleared: %s; %s; %s\t用户词未清除：%s；%s；%s
Cannot load opi_asr dynamic library (speech recognition unavailable). Tried:\t加载 opi_asr 动态库失败（语音识别不可用）。已尝试：
Fix: the installer should place libraries in the app directory; for development run \t修复：安装包应把库放在应用目录；开发时先 
Cannot load opi_ffi dynamic library (clipboard core unavailable). Tried:\t加载 opi_ffi 动态库失败（剪贴板内核不可用）。已尝试：
%s/%s (%s)\t%s/%s（%s）
; \t；
MB)\tMB）
%s (%s)\t%s（%s）
Clipboard core exception: %s: %s\t剪贴板内核异常：%s：%s
Clipboard core exception: %s\t剪贴板内核异常：%s
Failed to open file: %s\t打不开文件：%s
Failed to open folder: %s\t打不开文件夹：%s
Long-press for continuous delete\t长按连续删除
Long-press to lock Shift\t长按锁定大写
Long-press to switch system keyboard\t长按切换系统输入法
Switch input mode\t切换输入模式
Switch system keyboard\t切换系统输入法
Keyboard modes\t键盘模式
Rare characters\t生僻字
Toggle Simplified/Traditional\t切换简繁
Common symbols\t常用符号
Reading\t读音
Shift to \t切换到 
Pinyin big 9-key\t拼音大9键
Heng\t横
Shu\t竖
Pie\t撇
Na\t捺
Zhe\t折
Tap a symbol to set the custom key at the end of the left column\t点一个符号，设到左列末尾的自定义键
Multiple modes can be on; tap again to turn off\t可连开多个；再点一下关
Floating mode (unavailable)\t悬浮模式（不可用）
Game mode (unavailable)\t游戏模式（不可用）
iOS keyboard extensions cannot control the keyboard window; floating and game modes are unavailable.\tiOS 键盘扩展不能控制键盘窗口，悬浮/游戏不可用。
One-handed: off\t单手：关
One-handed: left\t单手：左
One-handed: right\t单手：右
Back to keyboard\t回键盘
No characters with this stroke count\t该笔画数下没有字
(Rare-character index not bundled · see ios/README.md)\t（生僻字索引未打包 · 见 ios/README.md）
Tap a symbol to insert\t点符号上屏
(Symbol library not ready)\t（符号库未就绪）
Tap to switch immediately\t选中即换
(Emoji library not ready)\t（表情库未就绪）
Sticker missing: \t贴纸缺失：
Copied; paste it now\t已复制，去粘贴
(Stickers not bundled)\t（贴纸未内嵌）
, copy image to clipboard\t，复制图片到剪贴板
Text exceeds the 256 KiB limit; not sent\t文本超过 256 KiB 上限，未发送
Pairing incomplete (rejected or timed out)\t配对未完成（对端拒绝或超时）
Pairing incomplete\t配对未完成
📋 Clipboard received · Insert\t📋 收到剪贴板 · 插入
Insert received clipboard text\t插入收到的剪贴板内容
Dismiss this clipboard content\t忽略这条剪贴板内容
Pairing requested by %s\t%s 请求配对
Pair with %s\t与 %s 配对
Pairing code: \t确认码：
Confirm that the other device shows the same 6-digit code, then decide whether to trust it.\t请确认另一台设备显示相同的 6 位数字，再决定是否信任。
Copied %s sticker; paste it now\t已复制%s贴纸，去粘贴
Open the Opi app to use cross-device transfer\t请打开小欧 App 使用跨设备传输
Open the Opi app to use voice input\t请打开小欧 App 使用语音
Voice result inserted\t已插入语音识别结果
No voice result found; retry or copy the text in the Opi app\t未找到语音结果；请在小欧 App 中重试或复制文本
Voice results need Full Access to insert; copy the text in the Opi app\t语音结果需完全访问才能回填；请在小欧 App 中复制
System on-device speech recognition\t系统本地语音识别
Recognition runs on-device; audio is processed in memory only, never written to disk or uploaded.\t识别在本机完成；音频只在内存中处理，不落盘、不上传。
Recording canceled\t录音已取消
Requesting speech recognition permission…\t正在请求语音识别权限…
First use requests speech recognition and microphone permissions.\t首次使用会请求语音识别与麦克风权限。
No speech recognition permission: allow Speech Recognition for Opi Input Method in Settings.\t没有语音识别权限：请在系统设置 → 小欧输入法 中允许「语音识别」。
Speech recognition is restricted by Screen Time or a device policy.\t系统限制了语音识别（家长控制或设备策略）。
Speech recognition permission was not granted; please retry.\t语音识别权限未授予，请重试。
Speech recognition permission status is unknown.\t语音识别权限状态未知。
No microphone permission: allow Microphone for Opi Input Method in Settings.\t没有麦克风权限：请在系统设置 → 小欧输入法 中允许麦克风。
Starting…\t正在开始…
Please wait.\t请稍候。
Stop & Recognize\t停止并识别
Listening…\t正在聆听…
Tap “Stop & Recognize” when finished.\t说完点「停止并识别」。
Recognition timed out; please retry.\t识别超时，请重试。
Speech recognition unavailable\t语音识别不可用
Retry recording\t重试录音
Record again\t重新录音
No speech detected\t没有识别到语音
Move closer to the microphone and speak more slowly, then retry.\t请靠近麦克风、放慢语速后重试。
Inserted into the keyboard\t已回填到键盘
Return to the input screen; the keyboard inserts it automatically when shown.\t回到输入界面，键盘出现时会自动插入。
If it was not inserted, long-press here to copy.\t若没有插入，可在这里长按复制。
Tap “Record again” when needed.\t需要时再点一次「重新录音」。
Language switched; the next recording uses the selected language.\t语言已切换；下一次录音会按所选语言识别。
Speak in the Opi app; recognition results are filled back into the keyboard.\t在小欧 App 里说话，识别结果回填到键盘。
Recognition language\t识别语言
Start recording\t开始录音
Recognition result\t识别结果
Recognition runs entirely on-device; audio is never written to disk or uploaded.\t识别完全在本机完成，录音不落盘、不上传。
Return to the input screen and the keyboard inserts it when shown; if not, long-press here to copy.\t回到输入界面后，键盘出现时会自动插入；若没有插入，可在这里长按复制。
Recognizing, please wait\t正在识别，请稍候
No speech recognition permission\t没有语音识别权限
Speech recognition is not supported for the selected language\t系统不支持所选语言的语音识别
On-device speech recognition is not supported on this device or language; download dictation languages in Settings and retry.\t此设备或语言暂不支持本地语音识别；请在系统设置中下载听写语言后重试。
Cannot enable microphone: %s\t无法启用麦克风：%s
Cannot open microphone: %s\t无法打开麦克风：%s
Subfolder under Documents/opi; leave empty for the default\tDocuments/opi 下的子目录，留空用默认
Received files go to Documents/opi/<subfolder>/<first 8 chars of transfer ID>; leave empty for Documents/opi.\t接收文件落在 Documents/opi/<子目录>/<传输 ID 前 8 位>；留空用 Documents/opi。
The iOS sandbox does not allow arbitrary absolute paths.\tiOS 沙盒不允许任意绝对路径。
Default receive\t默认接收
When on, transfers from paired devices are accepted and saved to the receive folder above without asking.\t开启后已配对设备发来的传输会直接接收并保存到上面的接收目录，不再弹窗确认。
Pairing succeeded\t配对成功
The Opi input method (opi) source code is open source under the MIT license; dictionary data and visual assets are licensed separately.\t小欧输入法（opi）源代码以 MIT 许可开源；词库数据与视觉资产按各自许可分发。
The Rust language, standard library and Cargo toolchain (The Rust Project and contributors)\tRust 语言、标准库与 Cargo 工具链（Rust 项目及其贡献者）
proptest / hound (testing and audio reading; development only)\tproptest / hound（测试与音频读取，开发期）
rime-ice (Wusong Pinyin), rime-essay, rime-luna-pinyin, rime-pinyin-simp, rime-terra-pinyin, rime-stroke, rime-wubi, rime-cangjie\trime-ice（雾凇拼音）、rime-essay、rime-luna-pinyin、rime-pinyin-simp、rime-terra-pinyin、rime-stroke、rime-wubi、rime-cangjie
Google Books Ngram Frequency (English association word source)\tGoogle Books Ngram Frequency（英文联想词源）
Hundred Family Surnames (public domain) and manually curated project tables\t百家姓（公有领域）与项目人工整理表
and contributors; see data/raw/LICENSES.md for per-source details and licenses\t及相关贡献者；逐条来源与许可见 data/raw/LICENSES.md
Chinese/English switch\t中英文切换
Logo and skin switch; click to cycle to the next skin\t品牌标识兼皮肤切换；单击换下一款皮肤
Show/hide the custom virtual keyboard\t显示/隐藏自绘虚拟键盘
Click to start/stop recording; Option-click to cancel. First use downloads the model (on-device recognition)\t单击开始/停止录音；Option 单击取消。首次使用会下载模型（本地识别）
Open the cross-device transfer page (send/receive files and text)\t打开跨设备传输页（收发文件/文本）
English Pro (englishpro) has no control surface on macOS — this button is disabled\t英文专业（englishpro）在 macOS 没有控制面 —— 本键已禁用
Wubi table not loaded — mode stays on Pinyin; put wubi86.opid in the dictionary folder\t五笔码表未装载 —— 模式停在拼音；请把 wubi86.opid 放进词库目录
O\t欧
⇄\t传
Opi: click to switch to the next skin\t小欧：单击换下一款皮肤
English mode\t英文模式
Full Pinyin\t全拼
Double Pinyin\t双拼
 dictionary not loaded\t词典未装载
Enable (off by default)\t启用（默认关）
: pairing code \t：确认码 
Clipboard settings…\t剪贴板设置…
Symbols panel…  ⌃⇧Z\t符号面板…  ⌃⇧Z
Emoji & stickers…\t表情与贴纸…
Status bar settings…\t状态栏设置…
Emoji & stickers\t表情与贴纸
Search emoji / kaomoji / stickers\t搜索表情 / 颜文字 / 贴纸
(Nothing in this category)\t（这一类没有内容）
(No matches)\t（没有匹配项）
Sticker asset missing; copy failed\t贴纸资源缺失，复制失败
Sticker\t贴纸
Tap a symbol to insert · panel stays open\t点符号上屏 · 面板保持打开
(No symbols in this category)\t（这一类没有可显示的符号）
(No matching symbols)\t（没有匹配的符号）
Search symbols\t搜索符号
Page \t第 
Symbol block %s\t符号块 %s
Stickers\t贴纸
Voice input unavailable: \t语音输入不可用：
; click to retry\t；单击重试
Voice input: click to download the model and enable (about \t语音输入：单击下载模型并启用（约 
 MB, on-device)\t MB，本地识别）
Voice input: click to start recording\t语音输入：单击开始录音
Downloading speech model \t正在下载语音模型 
: click to cancel\t：单击取消
%：单击取消\t%：单击取消
Loading speech model, please wait\t正在加载语音模型，请稍候
Recording: click to stop, Option-click to cancel\t正在录音：单击停止，Option 单击取消
Transcribing: click to cancel\t正在识别：单击取消
Voice input error: \t语音输入出错：
Speech model loading, please wait\t语音模型加载中，请稍候
Speech model ready; click the microphone to start\t语音模型已就绪，点击麦克风开始
Failed to download speech model: %s\t语音模型下载失败：%s
Failed to generate speech configuration\t语音配置生成失败
Failed to load speech model: %s\t语音模型加载失败：%s
Speech engine not ready\t语音引擎未就绪
Failed to start speech engine (%s)\t语音引擎启动失败（%s）
Failed to start microphone: %s\t麦克风启动失败：%s
No microphone input available\t没有可用的麦克风输入
Cannot convert microphone audio to 16 kHz mono\t无法把麦克风音频转换为 16 kHz 单声道
Speech recognition timed out\t语音识别超时
Speech recognition failed: %s\t语音识别失败：%s
Microphone permission denied: System Settings → Privacy & Security → Microphone\t麦克风权限被拒绝：系统设置 → 隐私与安全性 → 麦克风
Microphone permission is off: System Settings → Privacy & Security → Microphone\t麦克风权限未开启：系统设置 → 隐私与安全性 → 麦克风
Cannot obtain microphone permission\t无法获取麦克风权限
Opi virtual keyboard\t小欧虚拟键盘
Close virtual keyboard\t关闭虚拟键盘
Input %s\t输入 %s
Backspace (with an empty buffer, only deletes the input buffer, never host text)\t退格（空缓冲时只能删输入缓冲，不能删宿主文本）
Segment: insert syllable boundary ' (requires pinyin first)\t分词：插入音节边界 '（需先有拼音）
Reset: clear the current composition\t重输：清空当前组合
English 26-key layout\t英文 26 键
Number pad\t数字键盘
Input buffer is empty — macOS/IMK cannot delete characters in the host document\t输入缓冲已空 —— macOS/IMK 不能删除宿主文档里的字符
Enter was not handled by the engine\t回车未被引擎处理
Buffer is empty: the segment key needs pinyin first\t缓冲为空：分词键要先有拼音
Engine did not handle this key\t引擎未处理该键
Stroke dictionary not loaded — keys enter the buffer but produce no candidates\t笔画词典未装载 —— 按键会进缓冲，但没有候选
[\t【
]\t】
No speech content detected\t没有识别到语音内容
Emoji library not ready\t表情库未就绪
No category data (symbol_categories.tsv not bundled)\t没有类目数据（symbol_categories.tsv 未随包）
Rare-character index not bundled (rare_index.tsv) — nothing to select\t生僻字索引未随包（rare_index.tsv）⇒ 暂无可选内容
Copied \t已复制
 sticker; paste it now\t贴纸，去粘贴
Copy failed: clipboard unavailable\t复制失败：剪贴板不可用
Sticker data corrupted\t贴纸数据损坏
 items to \t 项到 
 characters (paired devices only; content not shown or logged)\t 字（仅已配对设备，内容不显示、不记录）
Saved to: \t已保存到：
Transfer request from %s\t收到 %s 的传输请求
Incomplete write: %s/%s\t写入不完整：%s/%s
；fcitx5：\t; fcitx5: 
Candidate readings \t候选拼音 
 etc.\t等
Item \t第 
 reading \t 项拼音 
, selected, tap to cancel\t，已选中，点击取消
, tap to show only this reading\t，点击只看这一读音
Switch to \t切换到 
Symbol block \t符号块 
Copied “\t已复制「
” (PNG + GIF) — press ⌘V to paste\t」（PNG + GIF）—— 按 ⌘V 粘贴
logo\tLOGO
%d items\t%d 项
Cannot load privacy policy\t无法加载隐私政策
Traditional Chinese\t繁体
Simplified Chinese\t简体
Category %s (%s items), current\t分类 %s（%s 个），当前
Symbol category %s.%s, selected\t符号类目 %s.%s，已选中
Emoji page, selected\t表情页，已选中
Emoji page\t表情页
Opi sticker\t小欧表情
Symbol %s\t符号 %s
%s key\t%s 键
Initials: nh → hello, zg → China\t声母缩写：nh → 你好、zg → 中国
The Wubi keycap shows the roots for each key; the top preview shows the main-root combination while typing (e.g. wq → Ren Jin).\t五笔键面显示每键字根；键入时顶部预览按主字根组合显示（如 wq → 人 金）。
Auto-commit a unique four-code candidate\t四码唯一自动上屏
Entry %s: format is invalid\t第 %s 条：格式不对
Entry %s: should be [shortcut, phrase]\t第 %s 条：应为 [字母, 短语]
Entry %s: shortcut and phrase must both be strings\t第 %s 条：字母和短语都必须是字符串
Entry %s: shortcut cannot be empty\t第 %s 条：字母不能为空
Entry %s: shortcut must contain English letters only\t第 %s 条：字母只能是英文字母
Entry %s: shortcut is too long (maximum %s)\t第 %s 条：字母过长（上限 %s 个）
Entry %s: phrase cannot be empty\t第 %s 条：短语不能为空
shortcut cannot be empty\t字母不能为空
shortcut must contain English letters only\t字母只能是英文字母
shortcut is too long (maximum %s)\t字母过长（上限 %s 个）
 (Chinese, English letters, digits, - _)\t（中文、英文字母、数字、- _）
Use only Chinese characters, ASCII letters, digits, hyphens (-) and underscores (_); spaces and other symbols are not allowed\t只能使用中文、英文字母、数字、短横线（-）和下划线（_），不能有空格或其他符号
Mode switch failed: the input method did not respond or returned an unknown reply\t模式切换失败：输入法无应答或应答不认得
The input method did not respond; please retry later\t输入法无应答，请稍后重试
English Pro key is unavailable; restart the input method and retry\t英文专业键暂不可用：请重启输入法后重试
English Pro key works only in English mode\t英文专业键只在英文输入法下有效
JSON format error: %s\tJSON 格式错误：%s
Unsupported file version: %s\t不支持的文件版本：%s
Disk write failed: %s\t写盘失败：%s
Auto-convert Chinese punctuation and paired quotes (independent of the full-width switch)\t中文标点与成对引号的自动转换（与全角开关相互独立）
. Uniformly scales all buttons on the bar (including en/pro, en26 keycaps) and their spacing; base 30dp (Windows multiplies by \t. 统一调整条上所有按钮（含 en/pro、en26 键帽）及其间距，基准 30dp（Windows 另乘 
Choose phrase file\t选择短语文件
Phrase file (*.json, *.tsv, *.csv, *.txt)\t短语文件 (*.json, *.tsv, *.csv, *.txt)
Phrase file (*.%s)\t短语文件 (*.%s)
File exceeds %s KB\t文件超过 %s KB
opi Candidate Window\t小欧输入法 候选窗
opi Tooltip\t小欧输入法 提示
Speech engine creation failed: %s\t语音引擎创建失败：%s
Enter pinyin\t输入拼音
Dictionary not loaded\t词库未装载
Nearby devices see this name; Chinese, English letters, digits, - _; renaming restarts transfer automatically.\t附近设备看到的名字：中文、英文字母、数字、- _；改名后自动重启传输。
Chinese punctuation (full-width marks)\t中文标点（。，；：“”……）
Chinese punctuation ⇄ ASCII punctuation\t中文标点（。，）⇄ 英文标点（.,）
Chinese characters, ASCII letters, digits, - - _ _; renaming restarts transfer automatically\t中文、英文字母、数字、- - _ _；改名后自动重启传输
Size mismatch (expected %s bytes)\t大小不符（应为 %s 字节）
Download %s failed: %s\t下载 %s 失败：%s
Paired with %s\t已与 %s 配对
Pairing with %s incomplete%s\t与 %s 的配对未完成%s
Too many entries (%s, currently %s); remove some files\t条目超过 %s 个（当前 %s 个），请减少文件
Path too long (over %s bytes): %s…\t路径过长（超过 %s 字节）：%s…
Duplicate path: %s\t存在重名路径：%s
Single file exceeds 2 GiB: %s\t单个文件超过 2 GiB：%s
(\t（
 (elapsed \t（已 
 s)\t 秒）
 KB\t KB
Size check failed: expected %s, got %s\t大小校验失败：期望 %s，实际 %s
Server returned HTTP %s\t服务器返回 HTTP %s
Download redirected to non-HTTPS, refused\t下载被重定向到非 HTTPS，已拒绝
Package exceeds 2 GiB\t安装包超过 2 GiB
Dictionary package size mismatch: %s, expected %s\t词库包大小不符：%s，应 %s
Dictionary package is missing files: %s\t词库包缺文件：%s
Clipboard core is not running; not sent\t剪贴板内核未启动，未发送
Transfer core is not running; not sent\t传输内核未启动，未发送
Opi · Smile\t小欧·笑
Opi · Joy\t小欧·欢乐
Opi · Sad\t小欧·沮丧
Opi · Cry\t小欧·哭
Opi · Scream\t小欧·惊恐
Opi · Angry\t小欧·愤怒
Opi · Plead\t小欧·撒娇
Opi · Wink\t小欧·卖萌
Opi · Pray\t小欧·讨好
Opi · Hammer\t小欧·敲打
Opi · Facepalm\t小欧·捂脸
Opi · Tongue out\t小欧·吐舌头
Voice model preparation failed; retry or download it again in Settings\t语音模型准备失败，请重试或在设置里重新下载
· The Windows installer adds a program-scoped inbound firewall rule for opi.exe on private/domain networks only (LAN discovery and encrypted sessions).\t· Windows 安装器会为 opi.exe 添加仅在专用/域网络生效的程序入站规则（局域网发现与加密会话）。
Model files are incomplete: download the model again under Settings → Speech\t模型文件不完整：请在设置 → 语音重新下载模型
Preparing model… %s\t正在准备模型… %s
Missing model file: %s\t缺少模型文件：%s
Failed to prepare model: %s\t准备模型失败：%s
Speech engine not installed\t未安装语音引擎
Download the speech engine (about \t是否下载语音引擎（约 
 MB) to use offline voice input? Choose Not now to skip; you can still download it later in Settings → Speech.\t MB）以使用离线语音输入？选择「暂不」将跳过，之后仍可在设置 → 语音里下载。
Not now\t暂不
Downloading speech engine…\t正在下载语音引擎…
Download the speech engine first (about \t请先下载语音引擎（约 
The speech engine and models are not bundled in any package; download them here with SHA-256 verification. SenseVoice is about \t语音引擎与模型均不随安装包内置；在此下载并做 SHA-256 校验。SenseVoice 约 
Long-press Space to record; recognition runs entirely on-device. The speech engine and models are not bundled in any package; download them below with SHA-256 verification.\t长按空格录音，识别完全在本地进行。语音引擎与模型均不随安装包内置，可在下方按需下载并做 SHA-256 校验。
Download normal installer\t下载普通安装包
Download basic installer\t下载基础安装包
Speech engine downloaded\t语音引擎已下载
Start voice recording?\t开始语音录音？
An app opened Opi's voice input. Confirm to start recording.\t有应用打开了小欧语音输入，确认后才会开始录音。
Continue\t继续
Speech engine path is not a regular directory\t语音引擎路径不是普通目录
Speech engine directory escapes the user data directory\t语音引擎目录逃逸了用户数据目录
`;
