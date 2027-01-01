// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

// 设置/关于页翻译表（从 I18n.ets 拆出守 500 行门禁；同步 shared/i18n/en-zh.tsv）。
export const I18N_TABLE_B: string = `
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
Vegetable\t菜地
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
· The Windows installer adds a program-scoped inbound rule for opi.exe on private/domain networks only.\t· Windows 安装器会为 opi.exe 添加仅在专用/域网络生效的程序入站规则。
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
Chinese\t中文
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
11 solid + 19 dynamic; tap to apply\t11 款纯色 + 19 套动态；点按即换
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
`;
