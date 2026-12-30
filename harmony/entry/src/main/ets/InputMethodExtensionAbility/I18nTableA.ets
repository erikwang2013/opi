// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

// 设置/关于页翻译表（从 I18n.ets 拆出守 500 行门禁；同步 shared/i18n/en-zh.tsv）。
export const I18N_TABLE_A: string = `English\tEnglish
Chinese\t中文
Settings\t设置
About\t关于
Advanced\t高级
Common\t常用
Appearance\t外观
Keys\t按键
Status bar\t状态栏
Symbols & emoji\t符号与表情
Dictionaries\t词库
Speech\t语音
Voice input\t语音输入
Speech engine\t语音引擎
Speech engine (native libraries)\t语音引擎（原生库）
Offline models (download before first use)\t离线模型（首次使用前下载）
Offline voice input\t离线语音输入
Extra dictionaries\t扩展词库
Extra dictionaries (Basic package)\t扩展词库（基础包）
Cross-device clipboard\t跨设备剪贴板
Clipboard\t剪贴板
Interface language\t界面语言
Learning\t学习
Fuzzy pinyin\t模糊音
Fuzzy pairs\t模糊音（逐对）
Typo correction\t拼音纠错
Abbreviated pinyin\t简拼
Smart association\t智能联想
Show own stickers in emoji\t表情中显示自有
Shuangpin layout\t双拼布局
Clear user words\t清除用户词库
Delete all learned user words\t删除所有学习到的用户词
Deletes learned user words and the local cache (irreversible); imported dictionaries are not affected.\t删除学习到的用户词与本地缓存（不可恢复）；不影响已导入的词库。
Delete all learned user words? This cannot be undone.\t将删除所有学习到的用户词，确定吗？
Clear\t清除
Clear finished\t清除已结束
Cancel\t取消
Delete\t删除
Save\t保存
Import\t导入
Export\t导出
Add\t添加
Edit\t编辑
Confirm\t确认
Reject\t拒绝
Remove\t移除
Pair\t配对
Stop\t停止
Retry\t重试
Close\t关闭
Back\t返回
Download\t下载
Downloading\t下载中
Cancel download\t取消下载
Start\t启动
Starting\t启动中
Running\t运行中
Stopped\t已停止
Enabled\t已启用
Disabled\t已关闭
Ready\t已就绪
Not downloaded\t未下载
Downloaded\t已下载
Bundled\t已内置
Included in the installer\t随安装包提供
Included in the Full package\t随完整包提供
Included in the installer\t已随安装包提供
Included in the Full package; no download needed.\t已随完整包提供，无需下载。
Bundled; no download needed\t已内置，无需下载
No speech-engine component is available for this platform.\t当前平台暂无语音引擎组件。
Unsupported device ABI (arm64-v8a / x86_64 only)\t当前设备 ABI 不支持（仅 arm64-v8a / x86_64）
No devices found\t没有发现设备
Nearby devices\t附近设备
Discovered devices\t已发现设备
Make sure both devices are on the same Wi-Fi and have this feature enabled.\t确认两台设备在同一 Wi-Fi，且两边都打开了本功能
Paired\t已配对
Not paired\t未配对
Connected\t已连接
Disconnected\t未连接
Online\t在线
Offline\t离线
Trusted\t已信任
Unnamed device\t未命名设备
Pairing status\t配对状态
Pairing confirmation\t配对确认
Verify pairing code\t核对配对数字
Numbers match — allow\t数字一致，允许
Local fingerprint\t本机指纹
Last received\t上次收到
Nothing received yet\t还没有收到过
Send\t发送
Send current clipboard\t发送当前剪贴板
Manual test: sends text only; never displays or records it.\t手动测试：只发送文本，不显示、不记录内容
Stop sharing\t停止共享
Disconnect all sessions and stop LAN listening immediately.\t立即断开所有会话并停止局域网监听
Security & network\t安全与网络
Off by default; syncs plain text only between paired devices on the same LAN.\t默认关闭；只在同一局域网、已配对设备之间同步纯文本
Off by default. When enabled, copied/cut text is sent to paired devices; remote text is written only to the local clipboard,\t默认关闭。开启后，本机复制/剪切的文本发到已配对设备；远端内容只写入本机剪贴板，
and is never pasted automatically. Config key ClipEnabled\t不会自动粘贴。配置键名 ClipEnabled
Enable cross-device clipboard\t开启跨设备剪贴板
Off: no clipboard listening and no network access\t关闭：不监听剪贴板，也不联网
Starting LAN listener…\t正在启动局域网监听…
Starting core…\t正在启动内核…
Connecting to host…\t正在连接宿主…
Enabled; starting core…\t已启用，正在启动内核…
Running · discovered\t运行中 · 已发现
device(s)\t台设备
Pair/remove from the app settings\t配对/移除请到应用设置
Version\t版本
Version \t版本 
Update\t更新
Check for updates\t检测更新
Checking…\t检测中…
Check for updates\t检测新版本
Checking for updates…\t正在检测更新…
Up to date\t已是最新版本
New version available\t发现新版本
Current version\t当前版本
Download latest\t下载最新版
Go to downloads\t前往下载页
Privacy policy\t隐私政策
Homepage\t官网主页
Blog\t博客
GitHub project\tGitHub 项目
Copyright\t版权
Code MIT licensed · open source\t代码 MIT 许可 · 开源
opi (Open People Input) · multi-platform IME\t小欧输入法（opi）· 多端输入法
opi (Open People Input) is a back-to-basics, multi-platform input method for everyone.\t小欧输入法（opi）是一款回归本质、人人可用的多端输入法。
Open People Input is open, simple and cross-platform,\tOpen People Input 开放、纯粹、跨端，
dedicated to an input experience free from interruption, surveillance and lock-in.\t致力于为每一位用户提供不被干扰、不被窥探、不被绑架的输入体验。
The engine ships with this app (libopi_ffi.so) and exposes no separate version to the app.\t引擎随本 App 一起打包（libopi_ffi.so），没有独立的版本出口，App 内读不到
Only the app version above is available.\t只有上面的 App 版本。
The Full package bundles the engine and both models (extracted on first use); Normal/Basic packages download the engine first, then models,\t完整包已内置引擎与两套模型（首次使用解压）；普通/基础包需先下载引擎，再在设置里下载模型，
SHA-256 verified per file. SenseVoice is about\t逐文件校验 SHA-256。SenseVoice 约
Whisper is about\tWhisper 约
including VAD).\t均含 VAD）。
Normal/Basic packages must first download the speech engine (about\t普通包/基础包需先下载语音引擎（约
before downloading models.\t再下载模型。
The engine follows the input mode: Chinese/Traditional uses SenseVoice; English Pro uses Whisper, other English uses SenseVoice. Switching mode switches the engine.\t语音引擎跟随输入模式：中文/繁体用 SenseVoice；英文 Pro 用 Whisper，普通英文用 SenseVoice。切换模式即切换引擎。
Long-press the spacebar to record; recognition stays on-device. The Full package bundles the engine and models; Normal/Basic packages download the engine first, then models.\t长按空格键录音，识别全部在本机完成。完整包内置引擎与模型；普通/基础包先下载引擎，再下载模型。
Enable voice input\t启用语音输入
On-device offline recognition; audio is processed in memory only, never written to disk or transcribed elsewhere. Off by default (config key SpeechEnabled).\t本地离线识别；音频只在内存中处理，不落盘、不记录正文。默认关闭（配置键 SpeechEnabled）
Voice input enabled: use the status-bar microphone to start/stop.\t语音输入已开启：点状态栏话筒开始/停止
Voice input disabled\t语音输入已关闭
The engine follows the input mode: Chinese/Traditional uses SenseVoice; English Pro uses Whisper, other English uses SenseVoice.\t引擎跟随输入模式：中文/繁体用 SenseVoice；英文 Pro 用 Whisper，普通英文用 SenseVoice。
Switching mode switches the engine; Chinese is the default.\t切换输入法模式即切换引擎，默认中文引擎。
Models live in the app-private files/asr directory and are removed on uninstall; each file is SHA-256 verified before use.\t模型存于应用私有目录 files/asr，卸载应用即删除；下载完成前会逐文件校验 SHA-256。
about\t约
Start download\t开始下载
auto-enabled after download\t下载完成
Download failed\t下载失败
Verify\t校验
Verification failed\t校验失败
Verified\t校验通过
File size mismatch\t文件大小不符
Network unavailable\t网络不可用
Unknown size\t未知大小
Wi-Fi recommended\t建议 Wi-Fi
This feature is off by default\t此功能默认关闭
View update\t查看更新
Pinyin method\t拼音方式
Input scheme\t输入方案
Input style\t输入风格
Wubi\t五笔
Wubi + Pinyin\t五笔拼音
Wubi only\t纯五笔
Full pinyin\t全拼
Shuangpin\t双拼
Candidate count\t候选个数
Candidate font size\t候选字号
Key size\t键大小
Skin\t皮肤
Solid colour\t纯色
Dynamic\t动态
Floating bar\t悬浮条
Symbols\t符号大全
Emoji\t表情
Kaomoji\t颜文字
Custom phrases\t自定义短语
English custom phrases\t英文自定义短语
Import dictionaries\t导入词库
Export dictionaries\t导出词库
System dictionaries\t系统词库
Dictionaries\t词典
Wubi tables\t五笔码表
Dictionary folder\t词库目录
Choose a dictionary file (*.tsv)\t选择词库文件（*.tsv）
Phrase\t短语
Trigger\t字母
Add phrase\t添加短语
Edit phrase\t编辑短语
Delete phrase\t删除短语
Export phrases\t导出短语
Import phrases\t导入短语
Choose file\t选择文件
Saved\t已保存
Deleted\t已删除
Added\t已添加
Exported\t已导出
Imported\t已导入
No phrases to import\t没有可导入的短语
No phrases yet. Tap Add or import from a file.\t还没有短语。点「添加」，或从文件导入。
No dictionaries imported yet.\t还没有导入过词库。
Loading dictionaries…\t正在加载词库…
Reading dictionary folder…\t正在读取词库目录…
Config file\t配置文件
Update check\t更新检测
Download full installer\t下载全量安装包
Download hot update\t下载热更新包
Hot update\t热更新包
Full installer\t全量安装包
License\t许可证
opi Settings\t小欧输入法 设置
opi Symbols\t小欧输入法 符号大全
opi Emoji\t小欧输入法 表情
Symbols\t符号
Open symbols\t打开符号页
Open emoji\t打开表情页
Chinese / English\t中英文切换
Learn word frequencies from your choices\t根据选词学习用户词频
Suggest candidates for adjacent-key slips, extra or missing letters\t相邻键错按 / 多打 / 少打一个字母也能出候选
Suggest common continuations after a word; off by default. Config key Association\t提交词语后联想常用续接词句；默认关闭。配置键名 Association
Master switch: on selects every pair, off clears them; fine-tune below. Config key FuzzyPairs\t总开关：开 = 全勾、关 = 全不勾；下面是逐组微调。配置键名 FuzzyPairs
Chinese punctuation: automatic conversion of ，。、 and paired quotes (independent of Full-width)\t中文标点 ，。、 与成对引号的自动转换（与全角开关相互独立）
Full-width ⇄ Half-width\t全角 ⇄ 半角
Simplified ⇄ Traditional\t简体 ⇄ 繁体
English ⇄ Pinyin\t英文 ⇄ 拼音
Symbols ⇄ Pinyin\t符号 ⇄ 拼音
Chinese ⇄ English (tap only; not on modifiers or long-press)\t中 ⇄ 英（轻按；组合键与长按不触发）
Tap Shift to switch Chinese/English\tShift 轻按切换中英文
Toggle key\t切换键
Input\t输入
Applies on the next IME start while it is not running.\t输入法没在跑时下次启动生效。
The IME reloads immediately after saving (Windows = control-plane reload; Linux = addon reload);\t保存后输入法立即重读（Windows = 控制面 reload；Linux = 重载 addon）；
Otherwise it applies on the next start/activation.\t没在跑时下次启动/激活生效。
Applies within one second after saving\t保存后 1 秒内跟随
The status bar is a separate process that polls every second; changes usually apply in 1–2 seconds without restarting.\t状态栏是独立进程、每秒轮询配置 ⇒ 改完通常 1–2 秒内按新尺寸重排，不用重启。
Show floating status bar\t弹出状态栏悬浮条
Show floating status bar\t显示状态栏悬浮条
Bar buttons (always shown)\t条上按钮（常驻）
Buttons kept when the bar is hidden\t窗口隐藏后仍保留的按钮
The candidate window and status bar follow within one second\t候选窗 / 状态栏 1 秒内跟随
Candidate font size saved\t候选字号已保存
Skins & appearance\t皮肤与外观
Solid-colour skin\t纯色皮肤
Dynamic skin\t动态皮肤
Artwork and colours change together\t插画与配色一起换
Colours only\t只换配色
Import / Export\t导入 / 导出
Import / export dictionaries\t导入 / 导出词库
Import / export phrases\t导入 / 导出短语
Import from clipboard\t从剪贴板导入
Export JSON\t导出 JSON
Export TSV\t导出 TSV
Export format\t导出格式
JSON (re-importable) / TSV (trigger⇥phrase, spreadsheet-friendly)\tJSON（可再导入）/ TSV（字母⇥短语，便于表格软件打开）
Copy to clipboard\t复制到剪贴板
Enable custom phrases\t启用自定义短语
Enable\t启用
Disable\t禁用
Disabled\t已禁用
Enable all\t全部启用
Disable all\t全部禁用
Disabled dictionaries\t停用词库
Dictionaries\t词库文件
Imported dictionaries\t导入的自定义词库
Bundled dictionaries\t随包词库
Read-only\t只读
Removable\t可删除
Name\t名称
Size\t大小
Status\t状态
Actions\t操作
Refresh\t刷新
Rescan\t重新扫描
Show in folder\t打开所在文件夹
Folder\t文件夹
Choose folder\t选择目录
Folder\t目录
License\t许可
Data sources and licenses\t数据来源与许可证
Open link\t打开链接
Copy\t复制
Paste\t粘贴
Cut\t剪切
Select all\t全选
Clear\t清空
Clear user words\t清空用户词
Clear failed (engine unavailable)\t清除失败（引擎不可用）
User words cleared\t已清除用户词库
Import successful\t导入成功
Import failed\t导入失败
Export successful\t导出成功
Export failed\t导出失败
Save failed\t保存失败
Copied to clipboard\t已复制到剪贴板
Copy failed\t复制失败
When nothing is focused, the page shows the failure reason.\t没有焦点时页面会把失败原因显示出来。
Open file\t打开文件
Rename failed\t重命名失败
The file is empty\t文件是空的
File is too large; import limit exceeded\t文件过大，超过导入上限
Unsupported file version\t不支持的文件版本
Invalid format\t格式错误
Limit reached\t已达上限
OK\t确定
Yes\t是
No\t否
On\t开
Off\t关
Changes apply immediately\t改动立即生效
Master switch; on = all pairs, off = per-pair selection disabled\t总开关；开 = 全选，关 = 逐组不生效
Auto-correct common typos\t允许常见误拼自动纠正
Initials-only input also produces candidates\t只用声母也能出候选
Suggest common continuations after commit (off by default)\t提交后联想常用续接词句（默认关闭）
User dictionary\t用户词库
User words live only in this keyboard process; iOS keeps no copy (no import/export).\t用户词只存在于本次键盘进程；iOS 端不落盘（无导入/导出）。
Chinese punctuation\t中文标点
When off, punctuation keys output ASCII punctuation\t关闭后标点键输出英文标点
Shuangpin layouts apply only when the input mode is Pinyin Shuangpin.\t双拼布局只在输入模式选「拼音双拼」时生效。
Keyboard modes (one-handed / dark / elder)\t键盘模式（单手 / 暗光 / 长辈）
Wubi (86 table)\t五笔（86 码表）
Skins (12 palettes)\t皮肤（12 款色板）
Dark mode\t暗光模式
Elder mode\t长辈模式
Larger text and higher-contrast colors\t更大字号与高对比配色
Show own stickers on the emoji page\t表情页显示「自有」贴纸
Same switch as Android/desktop; hidden by default\tAndroid/桌面同款开关，缺省隐藏
Tapping own stickers copies the image to the clipboard; iOS keyboard extensions cannot insert images into the host text field.\t自有贴纸点按会复制图片到剪贴板；iOS 键盘扩展不能直接往宿主文本框插图片。
opi v\t小欧输入法 v
About and links (home / project / blog / privacy policy)\t关于与链接（主页 / 项目 / 博客 / 隐私政策）
Settings are stored only in the keyboard extension's own container. The host app and the keyboard extension share no App Group, so the host app never reads or changes these settings — that is the real behaviour, not a pretend sync.\t设置只保存在键盘扩展自己的容器里。宿主 App 与键盘扩展没有配置 App Group，因此宿主 App 不会读取或修改这些设置 —— 真实情况如此，不假装同步。
Unavailable: floating / game mode — iOS keyboard extensions cannot control the keyboard window; English Pro mode — the C ABI exposes no switch; Wubi 98 — the table is not bundled on iOS (only 86).\t不可用：悬浮 / 游戏模式 —— iOS 键盘扩展不能控制键盘窗口；英文专业模式 —— C ABI 没有出口；五笔 98 方案 —— 码表未打包进 iOS（只能用 86）。
Engine not loaded; per-pair fuzzy pinyin is unavailable (the master switch is saved and applies once loaded).\t引擎未装载，逐组模糊音暂不可用（总开关仍会保存，装载后生效）。
, selected\t，已选中
Unknown\t未知
opi (Open People Input) is a back-to-basics, multi-platform input method for everyone. Open People Input is open, simple and cross-platform, dedicated to an input experience free from interruption, surveillance and lock-in.\t小欧输入法（opi）是一款回归本质、人人可用的多端输入法。Open People Input 开放、纯粹、跨端，致力于为每一位用户提供不被干扰、不被窥探、不被绑架的输入体验。
iOS does not allow keyboard extensions to use the microphone, so the opi keyboard has no voice button; use the system keyboard's dictation microphone (Settings → General → Keyboard → Enable Dictation).\tiOS 不允许键盘扩展使用麦克风，所以小欧键盘内没有语音按钮；请使用系统键盘的听写麦克风（设置 → 通用 → 键盘 → 启用听写）。
(engine bundled with the app; same version)\t（引擎随 App 打包，版本同上）
Engine\t引擎
(they differ; please report it)\t（两者不一致，请报告）
© 2026 erik.xyz · code under the MIT license (full text in the repository LICENSE); dictionary data is licensed separately from the code\t© 2026 erik.xyz · 代码按 MIT 许可（全文见仓库 LICENSE）；词库数据与代码分开授权
Emoji data\t表情数据
Emoji from OpenMoji (CC BY-SA 4.0); kaomoji from rime_kaomoji_dict (MIT); opi stickers/icons are proprietary project assets and require a license for commercial use\tEmoji 取自 OpenMoji（CC BY-SA 4.0）；颜文字取自 rime_kaomoji_dict（MIT）；小欧贴纸/图标为项目专有资产，商业使用需授权
Links\t链接
Tapping a link copies its address to the clipboard first, then tries to open the browser; keyboard extensions may not be allowed to open links, so you can paste the copied address into a browser.\t点链接会先复制地址到剪贴板，再尝试用浏览器打开；键盘扩展不一定会被允许打开链接，复制后可粘贴到浏览器。
Open\t打开
Download latest version\t前往下载新版本
Update check failed: \t检测更新失败：
Update check failed: \t检查更新失败：
Request timed out\t请求超时
Server returned HTTP \t服务器返回 HTTP 
Allow Full Access to check for updates online\t需要开启完全访问才能联网检测更新
Invalid version format\t版本号格式不正确
Invalid version information\t版本信息格式不正确
Wubi style\t五笔风格
Mixed-letter input\t非五笔字母混入方式
Direct letters\t直接字母
z key\tz键
Return key (before commit)\t回车行为（编码未上屏时）
Commit raw input\t上屏原文
Auto-commit the unique four-code candidate\t四码唯一自动上屏
iOS bundles only the Wubi 86 table: Android's 86/98 scheme choice is unavailable here.\tiOS 只打包了五笔 86 码表：Android 的 86/98 方案选择在此不可用。
Enable cross-device clipboard\t启用跨设备剪贴板
Refresh devices\t刷新设备
Runs only while the keyboard is visible; syncing stops when it is dismissed. iOS extensions cannot run in the background.\t只在键盘可见时运行，键盘收起后不同步；iOS 扩展没有后台常驻。
Received text appears as a top hint; it is inserted only when you tap Insert and is never written to the clipboard automatically.\t收到的内容只显示顶部提示，点「插入」才写入输入框；不会自动写剪贴板。
Tap the clipboard icon in the toolbar to send; reading the local clipboard may trigger the system paste prompt.\t发送需点工具条的剪贴板图标；读取本机剪贴板可能触发系统粘贴提示。
Networking and clipboard reads require Full Access in system settings; the feature is unavailable without it.\t联网与读取剪贴板依赖系统设置里的「完全访问」；未授权时功能不可用。
Without an App Group, pairing records live in the extension's private directory and are lost after reinstalling or system cleanup, so you must pair again.\t未配置 App Group 时配对记录存在扩展私有目录，重装或系统清理后需重新配对。
Off (default)\t已关闭（默认）
Sharing · runs while the keyboard is visible\t共享中 · 仅键盘可见时运行
On · starts when the keyboard is visible\t已开启 · 键盘可见时启动
Last source: \t最近来源：
Pairing pending · match the 6-digit code on both devices\t待确认配对 · 核对两台设备的 6 位数字
Trust\t信任
Reject %@\t拒绝 %@
Trust %@\t信任 %@
No devices found yet (same LAN and Local Network permission required)\t暂未发现设备（需同一局域网且已允许本地网络）
Revoke\t撤销
Revoke trust for %@\t撤销对 %@ 的信任
Pair with %@\t与 %@ 配对
Tap once, then confirm to clear\t清除后需要再次确认
Confirm clear\t确认清除
Tap once to confirm, then tap confirm again to clear\t点一次进入确认，再点确认才会清除
Clear all user words? Learning order will reset immediately and cannot be recovered.\t确定清除全部用户词？学习排序会立即回落，且不可恢复。
All user words cleared.\t已清除全部用户词。
Input preferences: changes apply immediately; saved values are restored from UserDefaults on restart. The Rust engine is the source of truth for defaults, not this page.\t输入偏好：改动立即生效；重启后从 UserDefaults 自动套用。默认值真源在 Rust 引擎，不在此处。
Learning (remember selected words)\t学习（记住选词）
Chinese punctuation (。，；：“”……)\t中文标点（。，；：“”……）
Full-width characters\t全角字符
(fuzzy-pair names unavailable: engine not loaded)\t（模糊音组名不可用：引擎未装载）
Smart association (suggest common continuations after commit; off by default)\t智能联想（提交后联想常用续接词句；默认关闭）
Auto-pair brackets (on by default)\t括号自动配对（默认开启）
Typing ( inserts ) and leaves the cursor in between; falls back to plain input when the host cannot move the cursor.\t打 ( 自动补 )，光标停在中间；宿主不支持光标回移时自动退回普通输入。
dictionary not loaded\t词典未装载
9/14-key and stroke are input schemes (not skins); they are disabled here and in the menu when the Wubi table is missing. Per-pair fuzzy pinyin overrides the master switch; selecting none = off.\t9/14 键与笔画属于输入方案（不是皮肤）；五笔码表未装载时菜单与这里都禁用。逐对模糊音会覆盖总开关，全不选 = 关闭。
Hardware shortcuts are fixed in InputController.swift (same table as Linux/Windows); this page is read-only.\t硬件快捷键固定在 InputController.swift（与 Linux/Windows 同一张表）；本页只读。
⌃ '        English ⇄ Pinyin\t⌃ '        英文 ⇄ 拼音
⌃ \\        Pinyin ⇄ symbol mode\t⌃ \\        拼音 ⇄ 符号模式
⇧ Space   Full width ⇄ half width\t⇧ Space   全角 ⇄ 半角
⌃ ⇧ F      Simplified ⇄ Traditional\t⌃ ⇧ F      简体 ⇄ 繁体
⌃ ⇧ Z      Open symbols panel\t⌃ ⇧ Z      打开符号面板
Virtual keyboard\t虚拟键盘
A self-drawn NSPanel; key taps go straight to the engine (no synthetic system key events): no Accessibility permission, no focus stealing, hardware keyboard unaffected.\t自绘 NSPanel，点键直接把键值喂给引擎（不注入系统按键）：不需要辅助功能授权，不抢焦点，硬件键盘不受影响。
Open virtual keyboard…\t打开虚拟键盘…
Layouts: 26 / 9 / 14 / stroke; the 9-key layout includes a 123 number panel. With an empty buffer, ⌫ only deletes the input buffer, never characters in the host document (IMK exposes no delete API).\t布局：26 / 9 / 14 / 笔画；9 键含 123 数字面板。空缓冲时 ⌫ 只能删输入缓冲，不能删宿主文档字符（IMK 无删除出口）。
“Shift tap toggles Chinese/English” (ShiftToggle): wired up (2026-10-28, claims flagsChanged via recognizedEvents); hosts that do not send modifier events (iTerm / VS Code) still need ⌃ '.\t「Shift 轻按切换中英文」（ShiftToggle）：已接（2026-10-28，经 recognizedEvents 申领 flagsChanged）；iTerm / VS Code 这类不送修饰键事件的宿主仍请用 ⌃ '。
11 solid palettes + 19 dynamic illustrations: solids change colors only, dynamic themes change both art and colors. Applies only to OPI-drawn panels (status bar, virtual keyboard, emoji/sticker panels); system candidates and the settings window keep the macOS appearance.\t11 款纯色 + 19 套动态插画：纯色只换配色，动态主题插画与配色一起换。只作用于 OPI 自绘面板（状态栏、虚拟键盘、表情/贴纸）；系统候选窗与设置窗本身保持 macOS 外观。
Current: \t当前：
Background\t底色
Text\t文字
`;
