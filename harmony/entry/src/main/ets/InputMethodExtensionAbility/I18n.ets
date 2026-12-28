// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

// 设置/关于页的中英语言层（2026-11-02）。只翻译这两类页面，键面与候选保持原样。
// 翻译表内嵌自 shared/i18n/en-zh.tsv（鸿蒙端没有运行时读 tsv 的通道）；查表顺序与
// Android/桌面一致：精确匹配 → 最长前缀匹配，查不到保留原文（宁可半句中文，不显示空串）。
//
// 语言态放 AppStorage 'opiLang'（0=中文，1=英文），落盘走 SettingsStore；页面用
// @StorageLink('opiLang') 订阅，切换后当帧重渲染。ensureLanguage() 在面板
// aboutToAppear 首次调用，从偏好灌入 AppStorage（设置页出现前 SettingsStore 已 init）。

import * as SettingsStore from './SettingsStore';
import { Palette, paletteFor } from './Palette';

export const LANG_KEY: string = 'opiLang';

const TABLE: string = `English\tEnglish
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
Hover\t悬停
Border\t边线
Accent\t强调
Dark mode (use dark panels when the skin is “Keep”)\t暗光模式（皮肤为「不改动」时用深色面板）
Elder mode (high-contrast monochrome panels, highest priority)\t长辈模式（高对比黑白面板，优先级最高）
Dark/Elder are local display modes on macOS (same origin as Android/Harmony); Linux desktop has neither.\t暗光/长辈是 macOS 端本地显示模式（Android/Harmony 同源）；Linux 桌面没有这两项。
Candidate font size: Linux controls it via classicui Font; macOS IMKCandidates accepts neither font size nor skin settings, so it is marked unavailable.\t候选字号：Linux 由 classicui 的 Font 控制；macOS 的 IMKCandidates 不接受字号/皮肤设置，标记为不可用。
Preview in status bar\t在状态栏预览
You can also cycle skins by clicking the status-bar logo (same as Linux).\t皮肤也可点状态栏 LOGO 循环切换（同 Linux）。
The status bar only appears while the opi input source is active\t状态栏只在 opi 输入源激活时显示
Switch to the opi input method and click again; this was an explicit requirement on 2026-10-21.\t切换到小欧输入法后再点一次；这是 2026-10-21 的明确要求。
The floating status bar appears only while the opi input source is active (IMK Activate/Deactivate). The “Show status bar” menu item shares this setting.\t悬浮状态栏只在 opi 输入源激活时出现（IMK Activate/Deactivate）。菜单「显示状态栏」与这里同源。
Show status bar\t显示状态栏
Persistent buttons\t常驻按钮
The mode button is always persistent (Linux has no StatusBarMode= key)\t模式按钮恒常驻（Linux 无 StatusBarMode= 键）
englishpro has no control surface on macOS: the button is shown but its action is disabled; you can hide it here\tenglishpro 在 macOS 无控制面：按钮会显示但动作禁用，可在这里隐藏
Scale\t缩放
ENPRO: macOS has no fcitx5 englishpro control surface — the feature is not faked; the button is disabled and explained. VK is off by default (same as Linux StatusBarVk=False).\tENPRO：macOS 没有 fcitx5 的 englishpro 控制面 —— 不伪造该功能，按钮禁用并给出说明。VK 默认关（同 Linux StatusBarVk=False）。
Open symbols panel…\t打开符号面板…
Open emoji & stickers…\t打开表情与贴纸…
Symbols: 22 category tabs + 12×6 grid + search; tapping a symbol inserts it and keeps the panel open. Emoji: Chinese groups/search, 12×6; kaomoji 6×6.\t符号：22 类竖条 + 12×6 网格 + 搜索，点符号直接上屏并保持面板打开。表情：中文分组/搜索，12×6；颜文字 6×6。
Show the Stickers page (ShowOwn, off by default)\t显示「贴纸」页（ShowOwn，默认关）
The stickers page uses shared/pet (PNG+GIF). Tapping a sticker writes the PNG+TIFF and original GIF to the clipboard and prompts ⌘V to paste; no synthetic key events and no Accessibility permission.\t贴纸页来自 shared/pet（PNG+GIF）。点贴纸把 PNG+TIFF 与 GIF 原文件写进剪贴板，提示按 ⌘V 粘贴；不合成按键、不要求辅助功能授权。
Emoji/kaomoji data ships with the app (data/raw/emoji.tsv, kaomoji.tsv); sticker mapping ships with the app (pet-map.tsv + stickers/, stickers-gif/). Missing files make the panel show as empty and log the reason.\t表情/颜文字数据随包（data/raw/emoji.tsv、kaomoji.tsv）；贴纸映射随包（pet-map.tsv + stickers/、stickers-gif/）。缺文件时面板如实显示为空并写日志。
Symbol-panel controls use the system appearance and do not follow skins; the status bar, virtual keyboard and emoji/sticker panels do.\t符号面板的控件是系统外观，不随皮肤改变；状态栏/虚拟键盘/表情贴纸面板随皮肤。
Chinese/English punctuation\t中英标点
Simplified/Traditional toggle\t简繁转换
English Pro\t英文专业
Mode\t模式
Full/Half width\t全半角
On-screen keyboard\t软键盘
Brand mark and skin switcher; click for the next skin\t品牌标识兼皮肤切换；单击换下一款皮肤
Chinese ⇄ English (same as ⌃')\t中文 ⇄ 英文（与 ⌃' 同判）
Chinese punctuation (。，) ⇄ ASCII punctuation (.,)\t中文标点（。，）⇄ 英文标点（.,）
Simplified ⇄ Traditional (same as ⌃⇧F)\t简体 ⇄ 繁体（与 ⌃⇧F 同判）
English normal ⇄ Pro (no englishpro control on macOS; disabled)\t英文普通 ⇄ 专业（macOS 没有 englishpro 控制面，已禁用）
Pinyin → Wubi → English 26-key cycle\t拼音 → 五笔 → 英文26键 循环
Show/hide the custom on-screen keyboard\t显示/隐藏自绘虚拟键盘
Open the symbols and emoji panel\t打开符号与表情面板
Open OPI settings\t打开 OPI 设置
Pinyin 9-key\t拼音9键
Pinyin 14-key\t拼音14键
Stroke\t笔画
Natural Code\t自然码
Microsoft\t微软
Xiaohe\t小鹤
Smart ABC\t智能ABC
Ziguang\t紫光
Pinyin++\t拼音加加
Keep\t不改动
Light\t浅色
Dark\t深色
Rice paper\t宣纸
Cinnabar\t朱砂
Fresh\t清爽
Azure\t湛蓝
Lemon\t柠檬
Sunset\t晚霞
Starlight\t星光
Wisteria\t紫藤
Pine\t松林
Meadow\t田园
Forest\t森林
Garden\t花园
Starry night\t星夜
City\t城市
Mountains\t山川
Sea\t大海
Pond\t池塘
Autumn\t秋色
Snow\t冬雪
Mist\t迷雾
Vegetable patch\t菜地
Sunset\t落日
Study\t书房
Kitchen\t灶台
Countryside\t乡村
Streetlight\t路灯
Dogs\t狗群
Cats\t猫群
OPI Settings\tOPI 设置
OK\t好
Imported TSV files are copied to ~/Library/Application Support/opi/dicts/ and loaded on restart; disabling affects only the engine's in-memory layer and keeps the file. Bundled system dictionaries (luna/trad/stroke) cannot be toggled off; wubi86 uses a separate table loader and is not in this list.\t导入的 TSV 复制到 ~/Library/Application Support/opi/dicts/，重启时自动装载；停用只影响引擎内存层，原文件保留。随包系统词典（luna/trad/stroke）不能启停；wubi86 走单独的码表装载，不在本列表。
Import dictionaries…\t导入词库…
Dictionary information unavailable (engine not loaded?)\t没有可用的词库信息（引擎未装载？）
Bundled\t随包
Not loaded\t未装载
entries not shown\t条未显示
User words\t用户词
The engine's user-word list (produced by learning from selections). Export/import uses the engine's native JSON; this layer never parses or rewrites it.\t引擎的用户词表（学习选词的产物）。导出/导入用引擎原生 JSON，不在本层解析或改格式。
Export user words…\t导出用户词…
Import user words…\t导入用户词…
Clear user words…\t清空用户词…
Delete a single word\t删除单个词
Enter a word to delete\t输入要删除的词
Only entries in the user-word list are deleted; system and imported dictionaries are unaffected.\t只删除用户词表里的条目；系统词库/导入词库不受影响。
Choose dictionary TSV (word<TAB>pinyin<TAB>frequency)\t选择词库 TSV（词<TAB>拼音<TAB>频次）
Cannot create dictionary directory\t建不了词库目录
Import failed (copying file)\t导入失败（复制文件）
The file cannot be read or has no valid rows (UTF-8 TSV, three columns: word<TAB>pinyin<TAB>frequency).\t文件读不到，或没有一行合法（UTF-8 TSV，三列：词<TAB>拼音<TAB>频次）。
Imported %@\t已导入 %@
entries\t条
This name cannot be toggled\t这个名字不能启停
Dictionary names containing commas cannot be expressed in the disabled list.\t词库名含逗号，停用名单无法表达。
Engine rejected the toggle\t引擎拒绝了启停
System dictionary or unknown name: %@\t系统词典或名字认不得：%@
Delete dictionary “%@”?\t删除词库「%@」？
This also deletes %@ and cannot be undone.\t会同时删掉 %@，不可撤销。
Cannot delete file\t删不掉文件
No user words to export\t没有可导出的用户词
The engine returned an empty string (dictionary not loaded or user-word list empty).\t引擎返回空串（词库未装载或用户词表为空）。
User words exported\t用户词已导出
Choose user-word JSON\t选择用户词 JSON
Engine rejected it: invalid JSON / version mismatch / list too large / not loaded.\t引擎拒绝：非法 JSON / 版本不符 / 词表过大 / 未装载。
User words imported\t用户词已导入
Cannot read file\t读不了文件
Clear user words?\t清空用户词？
All learned user words will be deleted; system and imported dictionaries are unaffected.\t学习积累的用户词会全部删除，系统词库与导入词库不受影响。
User words cleared\t已清空用户词
Memory cleared, but the user-word file could not be deleted\t内存已清空，但用户词文件删不掉
Old words may return after restart; check file permissions.\t重启后旧词可能复活，请检查文件权限。
Enter a word to delete\t请输入要删除的词
Deletion requested\t已请求删除
If “%@” was in the user-word list, it has been removed.\t若用户词表里有「%@」，已移除。
The wubi86 table is loaded. These controls match Linux by name and meaning; changes apply immediately (the engine clamps out-of-range values without clearing the buffer).\twubi86 码表已装载。以下旋钮与 Linux 同名同义，改动立即生效（越界由引擎钳制，不清缓冲）。
The wubi86 table is not loaded: the Wubi scheme will produce no candidates. Put wubi86.opid in Resources/dicts/ or ~/Library/Application Support/opi/ and restart. The values below can still be saved.\twubi86 码表未装载：五笔方案不会有候选。把 wubi86.opid 放进包的 Resources/dicts/ 或 ~/Library/Application Support/opi/ 后重启。下列值仍可先保存。
Style\t风格
Wubi + Pinyin mixed\t五笔拼音混输
Mixing mode\t混入方式
z key\tz 键
Return key\t回车行为
Clear buffer\t清空缓冲
Auto-commit a unique candidate\t唯一候选自动上屏
Auto-commit is on by default; when off, even a unique candidate stays in the bar. The return-key behavior applies only to non-empty Wubi buffers.\t自动上屏默认开；关闭后唯一候选也停在候选栏。回车行为只对非空缓冲的五笔态生效。
Switch to Wubi\t切换到五笔
The Wubi scheme shares one engine instance with Pinyin/Stroke; switching schemes clears the current buffer (engine contract).\t五笔方案与拼音/笔画共用同一个引擎实例；切换方案会清空当前缓冲（引擎约定）。
Wubi table not loaded\t五笔码表未装载
Put wubi86.opid in Resources/dicts/ or ~/Library/Application Support/opi/.\t把 wubi86.opid 放进包的 Resources/dicts/ 或 ~/Library/Application Support/opi/。
Switched to Wubi\t已切换到五笔
OPI input method\tOPI 小欧输入法
Download latest\t前往下载
Draft build: unsigned, not notarized, and not verified on real hardware.\t草案构建：未签名、未公证、未在真机运行验证。
Linux parity: status bar (logo/language/punctuation/Simplified-Traditional/mode/full-width/on-screen keyboard/symbols/settings), eight settings pages, 12 skins, dark/elder modes, symbols/emoji/kaomoji/stickers, and 26/9/14/stroke custom keyboards.\tLinux 对照：状态栏（LOGO/中英/标点/简繁/模式/全角/软键盘/符号/设置）、设置八页、12 皮肤、暗光/长辈、符号/表情/颜文字/贴纸、26/9/14/笔画自绘键盘。
Explicitly unavailable: ENPRO (no englishpro control surface on macOS; the status-bar button is disabled); system candidate window skins/font size; with an empty buffer, on-screen-keyboard backspace cannot delete host text. Stickers use the clipboard (PNG+GIF) and never inject ⌘V.\t明确不可用：ENPRO（englishpro 在 macOS 无控制面，状态栏按钮禁用）；系统候选窗皮肤/字号；空缓冲时软键盘退格不能删宿主文本。贴纸走剪贴板（PNG+GIF），不注入 ⌘V。
See macos/README.md for the full gap list and the “most uncertain APIs”.\t完整缺口表与「最不确定的 API」见 macos/README.md。
Chinese phrases match only on Chinese keyboards (Pinyin/9-key/14-key)\t中文套只在中文键盘（拼音/九键/十四键）匹配
English phrases match only on English keyboards\t英文套只在英文键盘匹配
Custom phrases: after you type the full shortcut, the phrase is ranked first; changes on this page apply immediately.\t自定义短语：输入完整字母后，短语排在候选最前，本页改动立即生效。
; file: \t；文件在 
.\t。
Enable %@ custom phrases\t启用%@自定义短语
%d entries\t共 %d 条
Limit reached (maximum %d entries)\t达到上限（最多 %d 条）
No phrases yet. Click Add in the top-right corner, or import from below.\t还没有短语。点右上角「添加」，或从下方导入。
‹ Previous\t‹ 上一页
Page %d of %d\t第 %d / %d 页
Next ›\t下一页 ›
Import & export\t导入与导出
Import supports JSON / TSV / CSV / shortcut=phrase / shortcut space phrase; duplicate shortcuts use the newly imported value, and one invalid entry rejects the whole import.\t导入支持 JSON / TSV / CSV / 字母=短语 / 字母 空格 短语；重复字母以新导入为准，任何一条非法则整份不写入。
Import…\t导入…
shortcut=phrase\t字母=短语
Export…\t导出…
JSON carries version 1 and can be re-imported as-is; line-based formats do not preserve newlines inside phrases.\tJSON 带 version 1，可原样再导入；行式格式不保留短语内的换行。
Saved, but the engine rejected it\t已保存，但引擎未接受
Delete phrase “%@”?\t删除短语「%@」？
Only this entry will be deleted and cannot be restored.\t只删除这一条，不可撤销。
The shortcut must contain English letters only (case-insensitive); the phrase appears after you type the full shortcut.\t字母只能是英文字母（大小写不敏感）；输入完整字母后出现短语。
Shortcut (a–z, up to %d letters)\t字母（a–z，最多 %d 个）
Shortcut cannot be empty\t字母不能为空
Shortcut must contain English letters only (a–z)\t字母只能是英文字母（a–z）
Shortcut can contain at most %d letters\t字母最多 %d 个
Phrase cannot be empty\t短语不能为空
The shortcut “%@” is already used by another phrase\t字母「%@」已被其它短语使用
Choose phrase file (JSON / TSV / CSV / shortcut=phrase)\t选择短语文件（JSON / TSV / CSV / 字母=短语）
File exceeds 1 MB\t文件超过 1 MB
File is not UTF-8 text\t文件不是 UTF-8 文本
Merged result exceeds the limit (maximum %d entries, currently %d)\t合并后达到上限（最多 %d 条，当前 %d 条）
Import complete\t导入完成
%d added, %d updated\t新增 %d 条，更新 %d 条
Sync plain-text clipboard over the same LAN: UDP discovery + encrypted TCP sessions. Off by default; both ends must show the same 6-digit confirmation code when pairing. Remote content is written to the clipboard only and never pasted automatically.\t同一局域网内同步纯文本剪贴板：UDP 发现 + TCP 加密会话。默认关闭；配对时两端必须显示同一个 6 位确认码。远端内容只写入剪贴板，不自动粘贴。
Starting or failed\t启动中或失败
This device: \t本机设备：
Error: \t错误：
Last source: \t最近一次来源：
 (written to this device's clipboard; not pasted automatically)\t（内容已写入本机剪贴板，未自动粘贴）
Enable cross-device clipboard (off by default)\t启用跨设备剪贴板（默认关）
Confirm that the other device shows the same 6-digit code before trusting it.\t请确认另一台设备显示相同的 6 位数字，再决定是否信任。
No devices found yet. Make sure both devices are on the same LAN and both have this switch enabled; macOS 15+ asks for Local Network permission on first listen.\t还没有发现设备。确认两台设备在同一局域网、都已开启本开关；macOS 15+ 首次监听时会请求本地网络权限。
Stop all\t一键停止
Turn the switch off and release the listening port. Paired devices keep their trust and work again when you turn it back on.\t关闭开关并释放监听端口。已配对设备仍保留信任，重新开启后可直接使用。
· Off by default; when enabled it communicates only on the LAN (UDP discovery + encrypted TCP sessions).\t· 默认关闭；开启后只在局域网内通信（UDP 发现 + TCP 加密会话）。
· Pairing requires both ends to verify the same 6-digit code; remote content is written to the clipboard only and never pasted automatically.\t· 配对必须由两端核对同一个 6 位数字；远端内容只写剪贴板，不自动粘贴。
· Clipboard content is never recorded and no history is kept; the state file stores only device identity and the trust table.\t· 不记录剪贴板内容，不做剪贴板历史；状态文件只存设备身份与信任表。
· On first listen the system asks for Local Network permission; if denied, the feature is unavailable until you allow it in System Settings.\t· 首次监听时系统会请求「本地网络」权限；拒绝后功能不可用，需到系统设置里放行。
 requests pairing\t 请求配对
 pairing\t 配对中
Settings…\t设置…
About OPI\t关于 OPI
remaining\t其余
Put the matching .opid in the bundle’s Resources/dicts/ or ~/Library/Application Support/opi/.\t把对应 .opid 放进包的 Resources/dicts/ 或 ~/Library/Application Support/opi/。
Not checked yet\t尚未检测
Up to date (v%@)\t已是最新版本（v%@）
New version available v%@ (current v%@)\t发现新版本 v%@（当前 v%@）
Update check failed: \t检测失败：
Network error: \t网络错误：
No response from server\t服务器无响应
Server returned \t服务器返回 
Version information has no valid version number\t版本信息缺少有效版本号
Current version unknown\t当前版本号未知
If Windows cannot find devices, check that the installer's program-scoped firewall rule is enabled.\tWindows 若发现不到设备，请确认安装器添加的程序级防火墙规则未被禁用。
· The Windows installer adds a program-scoped inbound rule for opi.exe on all network types.\t· Windows 安装器会为 opi.exe 添加覆盖全部网络类型的程序入站规则。
If it still cannot connect, check in Windows Security that the rule is enabled.\t若仍连不上，请到 Windows 安全中心确认该规则未被禁用。
Chinese\t中文短语
English\t英文短语
The file is not UTF-8\t文件不是 UTF-8
Missing phrases field\t缺少 phrases 字段
phrases must be an array\tphrases 必须是数组
Top level must be a JSON object or array\t顶层必须是 JSON 对象或数组
Missing separator (expected shortcut=phrase / shortcut phrase / TSV / CSV)\t缺少分隔符（应为 字母=短语 / 字母 短语 / TSV / CSV）
Quotes may only appear at the start of a field\t引号只能出现在字段开头
Unclosed quote\t引号未闭合
Expected two columns (shortcut,phrase)\t应为两列（字母,短语）
Serialization failed\t序列化失败
Engine rejected the phrase table (not loaded or validation failed)\t引擎拒绝了短语表（未装载或校验不过）
Engine did not accept the enabled state\t引擎未接受启用状态
JSON format error: \tJSON 格式错误：
Unsupported file version: \t不支持的文件版本：
No text in the local clipboard\t本机剪贴板没有文本
Text exceeds the 256 KiB limit and was not sent\t文本超过 256 KiB 上限，未发送
Clipboard sent\t已发送剪贴板
Pairing not completed (peer rejected or timed out)\t配对未完成（对端拒绝或超时）
Paired successfully\t配对成功
Pairing not completed\t配对未完成
Send failed: peer offline or session closed\t发送失败：对端离线或会话已断开
Send failed\t发送失败
Clipboard core error\t剪贴板内核报错
Enable cross-device clipboard in Settings first\t请先在设置里开启跨设备剪贴板
Allow Full Access for this keyboard in system settings first\t请先在系统设置里为本输入法开启完全访问
Local clipboard text exceeds 256 KiB and was not sent\t本机剪贴板文本超过 256 KiB，未发送
Received remote text but failed to write it to the local clipboard\t收到远端文本，但写入本机剪贴板失败
Peer rejected or timed out\t对端拒绝或超时
Entry %d: \t第 %d 条：
Line %d: \t第 %d 行：
invalid format\t格式不对
Shortcut and phrase must both be strings\t字母和短语都必须是字符串
Shortcut must contain English letters only\t字母只能是英文字母
Shortcut too long (maximum %d)\t字母过长（上限 %d 个）
Pairing incomplete: \t配对未完成：
Pairing incomplete: peer rejected or timed out\t配对未完成：对端拒绝或超时
Bundled symbol categories: %d · 12×6 per page\t随包符号类目：%d 类 · 每页 12×6
Bundled category table not found — the panel falls back to the engine's common symbol blocks (fewer categories)\t未找到随包类目表 —— 面板会回退到引擎常用符号块（类目更少）
Emoji %d · Kaomoji %d · Stickers %d (ShowOwn)\t表情 %d 个 · 颜文字 %d 个 · 贴纸 %d 个（ShowOwn）
Manual connect\t手动连接
Probe\t探测
Peer IP (e.g. 192.168.1.5)\t对方 IP（例如 192.168.1.5）
If auto-discovery is blocked by the router or firewall, enter the LAN IP shown on the other device's settings.\t自动发现被路由器或防火墙拦住时，输入对方设置页显示的局域网 IP
If auto-discovery is blocked by the router or firewall, enter the LAN IP shown on the other device's settings; the peer replies automatically.\t自动发现被路由器或防火墙拦住时，输入对方设置页显示的局域网 IP；对端收到探测会自动回复。
Probe sent; the peer will appear under Nearby devices if online.\t已发送探测；对方在线会出现在附近设备
Invalid IP address\tIP 格式不正确
· If ufw/firewalld is enabled, allow program inbound LAN connections.\t· 如启用了 ufw/firewalld，请按程序放行局域网入站连接。
Discovering LAN devices…\t正在发现局域网设备…
Enable this feature on both devices for automatic discovery; if the router blocks broadcasts, use Manual connect below.\t两边都打开本功能即可自动发现；若路由器拦截广播，可用下方手动连接
Discovering LAN devices… enable this feature on both devices for automatic discovery;\t正在发现局域网设备…两边都开启本功能即可自动发现；
If the router blocks broadcasts, use Manual connect below and enter the peer IP.\t若路由器拦截广播，可用下方「手动连接」输入对方 IP。
On Windows, make sure the installer's program-scoped firewall rule is enabled.\tWindows 请确认安装器添加的程序级防火墙规则未被禁用。
Done\t已完成
Canceled\t已取消
Failed\t失败
Open folder\t打开文件夹
Save name\t保存名称
Save folder\t保存目录
Device name saved\t设备名已保存
Cross-device transfer\t跨设备传输
Send/receive text/clipboard with selected device only\t只和选中设备收发文本/剪贴板
Up to 256 KiB, sent only to paired devices\t不超过 256 KiB，只发给已配对设备
Chinese/English letters, digits, - _ (full-width allowed); leave empty for the system default name\t中文/英文/数字/-/_（可全角），留空用系统默认名
Pick from the system file picker, up to 128\t从系统文件选择器选择，最多 128 个
Pick from the system gallery, up to 128\t从系统相册选择，最多 128 个
Transfer engine is not running; reopen the keyboard\t传输内核未启动，请重新打开键盘
Transfer history\t传输记录
Select a device first, then enable directed send/receive\t先选择一台设备，再开启定向收发
Select a device first\t先选设备
Discovery and transfer running\t发现与传输运行中
Discover nearby paired devices to send files/folders/media/text/clipboard; off by default\t发现附近已配对设备，传送文件/文件夹/媒体/文本/剪贴板；默认关闭
Send text\t发送文本
Send to\t发送给
Photos / videos\t图片 / 视频
Show open-source credits (Rust/crates, dictionaries, platforms, emoji, speech, LocalSend)\t展开开源致谢（Rust/crate、词库、平台、表情、语音、LocalSend）
Connected · Paired\t已连接 · 已配对
Selected\t已选择
The paired device is offline; send again after it comes online.\t已配对设备当前不在线；等它上线后再发送。
Current target\t当前目标
Receive\t接收
Receive subfolder, leave empty for Download/opi\t接收子目录，留空用 Download/opi
Received files are saved under the app sandbox Download/opi. HarmonyOS does not grant public Downloads write access to normal input-method extensions; uninstalling removes this folder, so move important files out in time.\t接收文件保存在应用沙箱 Download/opi。HarmonyOS 未向普通输入法扩展开放公共 Downloads 写入权限；卸载应用会删除该目录，重要文件请及时转存。
Receive folder saved\t接收目录已保存
Collapse\t收起
Hide open-source credits\t收起开源致谢
File\t文件
Text\t文本
No transfers yet. Incoming requests will wait here for confirmation.\t暂无传输。收到的请求会在这里等待确认。
No devices found. Make sure both devices are on the same LAN, both have transfer enabled, and this device is not limited by Basic experience mode.\t未发现设备。确保两台设备在同一局域网、都打开传输开关，且本机未被基础体验模式限制。
Disconnected · Paired\t未连接 · 已配对
From\t来自
Preparing bundled speech model…\t正在准备内置语音模型…
Listening… a segment is committed every 3 seconds; tap the mic again to finish\t正在听… 每 3 秒自动上屏一段，再点麦克风结束
...\t等
Read the current system clipboard and send it; content is not shown or logged\t读取当前系统剪贴板并发送，内容不显示、不记录
Cross-device transfer runs only while the keyboard input session is active; hiding the keyboard interrupts unfinished transfers.\t跨设备传输只在键盘输入会话内运行；键盘收起会中断未完成的传输。
Enter the text to send\t输入要发送的文本
No paired devices yet: go to Settings → Cross-device clipboard and confirm the 6-digit code with the other device.\t还没有已配对设备：先到 设置 → 跨设备剪贴板 与对方核对 6 位数字完成配对。
Select\t选择
Select a whole folder; the engine sends it recursively\t选择整个目录，内核递归发送
Nearby devices · Files / folders / media / text / clipboard\t附近设备 · 文件 / 文件夹 / 媒体 / 文本 / 剪贴板
items\t项
English\t英文
Clipboard engine is not ready; try again shortly\t剪贴板内核未就绪，请稍后重试
Cross-device clipboard is off; not sent\t跨设备剪贴板未开启，未发送
User words are stored in this app's container; import/export is not supported.\t用户词保存在本机应用容器内；不支持导入/导出。
Transfer\t传输
中文\t中文
Failed to prepare the built-in voice model; retry or reinstall the full package\t内置语音模型准备失败，请重试或重新安装完整包
Voice engine initialisation failed\t语音引擎初始化失败
Voice engine initialisation failed: \t语音引擎初始化失败：
Voice model failed to load\t语音模型加载失败
Voice model failed to load: \t语音模型加载失败：
Voice model not downloaded; go to Settings → Voice input to download\t语音模型尚未下载，请到「设置 → 语音输入」下载
Download voice models\t下载语音模型
Built-in model (prepared on first use)\t内置模型（首次使用时自动准备）
On-device recognition; audio is never uploaded; a mic appears on the keyboard toolbar when enabled\t本地识别，录音不上传；开启后键盘工具条出现麦克风
Model\t模型
Downloading model\t正在下载模型
Preparing built-in model…\t正在准备内置模型…
Voice model unavailable\t语音模型不可用
Retry download\t重试下载
Retry preparation\t重试准备
Cannot open microphone: \t无法打开麦克风：
Preparing local voice model…\t正在准备本地语音模型…
Recognising…\t正在识别…
No speech recognised; try again\t没有识别到语音，请重试
Recognition timed out; try again\t识别超时，请重试
Failed to parse speech event\t语音事件解析失败
Speech recognition error\t语音识别出错
Speech recognition failed\t语音识别失败
Microphone permission required: allow opi to use the microphone in system settings\t需要麦克风权限：请在系统设置中允许小欧输入法使用麦克风
Audio processing cannot keep up; record a shorter clip\t音频处理跟不上，请缩短录音
Last pairing\t上次配对
Runs only while typing on the keyboard; off by default\t仅在键盘输入时运行；默认关闭
Allow\t允许
Basic experience mode restricts background network and clipboard access; if devices are never found, leave Basic experience mode in system settings and retry.\t基础体验模式会限制后台网络与剪贴板能力；若始终发现不到设备，请在系统设置中退出基础体验模式后重试。
Send the current clipboard to a paired device\t把当前剪贴板发到已配对设备
Received text is written to the system clipboard only and is never pasted automatically; return to the app and paste manually.\t收到的文本只写入系统剪贴板，不会自动粘贴；请回到应用里手动粘贴。
Last source\t最近来源
No devices found. Make sure both devices are on the same LAN, both have the switch on, and this device is not restricted by Basic experience mode.\t未发现设备。确保两台设备在同一局域网、都打开开关，且本机未被基础体验模式限制。
Verify both devices show the same 6-digit code; reject if they differ.\t核对两台设备显示相同的 6 位数字；不一致请拒绝。
Confirm removal\t确认移除
Stop sharing now\t立即停止共享
The system restricts background clipboard reads: tap Paste to sync once manually, or copy again and sync immediately.\t系统限制后台读取剪贴板：点「粘贴」手动同步一次，或从系统复制后立即同步。
Devices\t设备
Link copied\t链接已复制
The HarmonyOS IME extension cannot open a browser directly; tap the link to copy the address and open it in a browser.\t鸿蒙输入法扩展不能直接拉起浏览器；点链接复制地址后到浏览器打开。
11 solid colours + 19 dynamic themes; applies on selection\t11 款纯色 + 19 套动态；选中即换
Use Traditional Chinese dictionary for Chinese input\t中文输入使用繁体词库
About and links\t关于与链接
Delete learned word frequencies; built-in dictionaries are unaffected\t删除学习积累的词频；内置词库不受影响
One-handed mode: off\t单手模式：关
One-handed mode: right\t单手模式：右手
One-handed mode: left\t单手模式：左手
Show Opi sticker category in the emoji page\t在表情页显示小欧贴纸分类
Large-key keyboard and panels\t大字号键盘与面板
Common / Keys / Appearance / About\t常用 / 键盘 / 外观 / 关于
Floating mode\t悬浮模式
Shorter keyboard to reduce obstruction\t更矮的键盘，减少遮挡
Dark keyboard palette\t深色键盘配色
Gaming mode\t游戏模式
Clear all user words?\t确认清除全部用户词？
Overview / copyright / project links\t简介 / 版权 / 项目地址
Traditional mode\t繁体模式
English Pro mode\t英文专业模式
English candidates and suggestions; when off, letters are committed directly\t英文候选与联想；关闭时字母直接上屏
Show open-source credits\t展开开源致谢
Tapping a link copies the address to the clipboard first, then tries to open the browser;\t点链接会先复制地址到剪贴板，再尝试用浏览器打开；
Show cross-device transfer icon in the toolbar\t在工具条显示跨设备传输入口
Show cross-device transfer icon in the toolbar (off by default)\t工具条显示跨设备传输入口（默认关）
Use only Chinese characters, ASCII letters, digits, hyphens (- －) and underscores (_ ＿); spaces and other symbols are not allowed\t只能使用中文、英文字母、数字、短横线（- －）和下划线（_ ＿），不能有空格或其他符号
Up to 64 bytes (about 21 Chinese characters)\t最多 64 字节（中文约 21 个字）
Chinese characters, ASCII letters, digits, - － _ ＿; renaming restarts transfer automatically\t中文、英文字母、数字、- － _ ＿；改名后自动重启传输
Send → \t发送 → 
Clipboard text sent\t已发送剪贴板文本
Text sent\t已发送文本
Transfer submitted\t已提交传输
Receive ← \t接收 ← 
Unknown device\t未知设备
No paired online devices\t没有已配对且在线的设备
Sends through trusted devices' clipboard channel (up to 256 KiB); never pastes automatically.\t经已信任设备的剪贴板通道发送（最多 256 KiB），不会自动粘贴。
Absolute path; leave empty for ~/Downloads/opi\t绝对路径，留空用 ~/Downloads/opi
Input mode\t输入模式
Keyboard\t键盘
Keyboard layout and input scheme\t键盘布局与输入方案
Narrow and center the keyboard; draggable\t键盘收窄居中，可拖动
Stop recording\t停止录音
When off, send to and receive from all paired devices\t关闭时发给所有已配对设备，也接收所有设备
Waiting for keyboard input session\t等待键盘输入会话
Current v\t当前 v
Cannot open the browser directly; download link copied: \t无法直接打开浏览器，下载链接已复制：
Open manually: \t请手动访问：
 (current v\t（当前 v
%d 项\t%d items
Item %d/%d\t第 %d/%d 项
Full package\t完整包
Normal package\t普通包
Basic package\t基础包`;

interface LangPair {
  en: string;
  zh: string;
}

function parsePairs(text: string): LangPair[] {
  const out: LangPair[] = [];
  const lines: string[] = text.split('\n');
  for (let i = 0; i < lines.length; i++) {
    const line: string = lines[i];
    const tab: number = line.indexOf('\t');
    if (tab <= 0) {
      continue;
    }
    out.push({ en: line.substring(0, tab), zh: line.substring(tab + 1) });
  }
  return out;
}

function hasAsciiLetter(s: string): boolean {
  for (let i = 0; i < s.length; i++) {
    const c: string = s.charAt(i);
    if ((c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')) {
      return true;
    }
  }
  return false;
}

const pairs: LangPair[] = parsePairs(TABLE);
const enToZh: Map<string, string> = new Map<string, string>();
const zhToEn: Map<string, string> = new Map<string, string>();
for (let i = 0; i < pairs.length; i++) {
  const p: LangPair = pairs[i];
  zhToEn.set(p.zh, p.en);
  if (p.en.length >= 2 && hasAsciiLetter(p.en) && !enToZh.has(p.en)) {
    enToZh.set(p.en, p.zh);
  }
}
const zhPrefixes: string[] = [];
const enPrefixes: string[] = [];
zhToEn.forEach((_v: string, k: string) => {
  if (k.length >= 2) {
    zhPrefixes.push(k);
  }
});
zhPrefixes.sort((a: string, b: string): number => b.length - a.length);
enToZh.forEach((_v: string, k: string) => {
  if (k.length >= 2) {
    enPrefixes.push(k);
  }
});
enPrefixes.sort((a: string, b: string): number => b.length - a.length);

/** 英文键/旧中文文案双向查表：英文界面返回英文，中文界面返回中文。 */
export function t(text: string): string {
  if (text.length === 0) {
    return text;
  }
  const englishNow: boolean = AppStorage.get<number>(LANG_KEY) === 1;
  if (englishNow) {
    const hit: string | undefined = zhToEn.get(text);
    if (hit !== undefined) {
      return hit;
    }
    for (let i = 0; i < zhPrefixes.length; i++) {
      const key: string = zhPrefixes[i];
      if (text.startsWith(key)) {
        const en: string | undefined = zhToEn.get(key);
        if (en !== undefined) {
          return en + text.substring(key.length);
        }
      }
    }
    return text;
  }
  const hit: string | undefined = enToZh.get(text);
  if (hit !== undefined) {
    return hit;
  }
  for (let i = 0; i < enPrefixes.length; i++) {
    const key: string = enPrefixes[i];
    if (text.startsWith(key)) {
      const zh: string | undefined = enToZh.get(key);
      if (zh !== undefined) {
        return zh + text.substring(key.length);
      }
    }
  }
  return text;
}

let ensured: boolean = false;

/** 首次进设置/关于页：把落盘语言灌进 AppStorage（之后切换即时生效并落盘）。 */
export function ensureLanguage(): void {
  if (ensured) {
    return;
  }
  ensured = true;
  AppStorage.setOrCreate<number>(LANG_KEY, SettingsStore.load().lang === 1 ? 1 : 0);
}

export function setLanguage(lang: number): void {
  const value: number = lang === 1 ? 1 : 0;
  AppStorage.setOrCreate<number>(LANG_KEY, value);
  SettingsStore.saveLanguage(value);
}

/** 设置页/关于页顶部的中英切换行；选中项加粗并用强调色。 */
@Component
export struct LanguageRow {
  @StorageLink('opiLang') lang: number = 0;
  @StorageLink('opiSkin') skin: number = 0;
  @StorageLink('opiDark') dark: number = 0;
  @StorageLink('opiElder') elder: number = 0;

  private pal(): Palette {
    return paletteFor(this.skin, this.dark === 1, this.elder === 1);
  }

  @Builder
  Choice(label: string, value: number) {
    Text(label)
      .fontSize(this.elder === 1 ? 15 : 13)
      .fontWeight(this.lang === value ? FontWeight.Bold : FontWeight.Normal)
      .fontColor(this.lang === value ? this.pal().accent : this.pal().dimFg)
      .padding({ left: 10, right: 10, top: 6, bottom: 6 })
      .onClick(() => {
        setLanguage(value);
      })
  }

  build() {
    Row() {
      Text(t('Interface language'))
        .fontSize(this.elder === 1 ? 16 : 14).fontColor(this.pal().panelFg)
        .layoutWeight(1)
      this.Choice('Chinese', 0)
      this.Choice('English', 1)
    }
    .width('100%').padding({ left: 14, right: 14, top: 8, bottom: 8 })
  }
}
