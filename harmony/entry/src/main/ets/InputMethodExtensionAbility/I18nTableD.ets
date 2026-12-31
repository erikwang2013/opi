// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

// 设置/关于页翻译表（从 I18n.ets 拆出守 500 行门禁；同步 shared/i18n/en-zh.tsv）。
export const I18N_TABLE_D: string = `HarmonyOS: ArkTS, ArkUI, HarmonyOS SDK\tHarmonyOS：ArkTS、ArkUI、HarmonyOS SDK
Windows: Text Services Framework (TSF), IMM32, Win32\tWindows：Text Services Framework（TSF）、IMM32、Win32
Desktop: Compose for Desktop, Skiko, JNA\t桌面：Compose for Desktop、Skiko、JNA
Emoji and kaomoji\t表情与颜文字
OpenMoji (CC BY-SA 4.0, OpenMoji Project and contributors)\tOpenMoji（CC BY-SA 4.0，OpenMoji 项目及贡献者）
Unicode emoji data (Unicode Consortium)\tUnicode emoji 数据（Unicode 联盟）
Speech recognition\t语音识别
sherpa-onnx (k2-fsa project and contributors)\tsherpa-onnx（k2-fsa 项目及贡献者）
SenseVoice (FunAudioLLM / Alibaba Tongyi Lab and contributors)\tSenseVoice（FunAudioLLM / 阿里通义实验室及贡献者）
Whisper (OpenAI and contributors)\tWhisper（OpenAI 及贡献者）
Silero VAD (Silero team and contributors)\tSilero VAD（Silero 团队及贡献者）
ONNX Runtime (Microsoft and contributors)\tONNX Runtime（Microsoft 及贡献者）
LocalSend (interaction and protocol inspiration for cross-device transfer; LocalSend project and contributors)\tLocalSend（跨设备传输的交互与协议思路参考；LocalSend 项目及贡献者）
Other\t其他
Thanks to all contributors who submit code, data, and issue reports on GitHub, crates.io, Maven Central, and other communities.\t感谢所有在 GitHub、crates.io、Maven Central 等社区提交代码、数据与问题报告的贡献者。
Cannot load privacy policy: \t无法加载隐私政策：
Apple: Swift, UIKit, InputMethodKit, AppKit\tApple：Swift、UIKit、InputMethodKit、AppKit
Linux: fcitx5\tLinux：fcitx5
rime_kaomoji_dict (MIT, Copyright (c) 2023 aoguai)\trime_kaomoji_dict（MIT，Copyright (c) 2023 aoguai）
Control request too large\t控制请求过大
Control request is not valid JSON\t控制请求不是合法 JSON
Invalid token\ttoken 无效
enable is missing on\tenable 缺少 on
Invalid IP address\tip 不合法
peer must be 32 hex characters\tpeer 必须是 32 位十六进制
confirm is missing accept\tconfirm 缺少 accept
send is missing text\tsend 缺少 text
send_files is missing files\tsend_files 缺少 files
files list is invalid or exceeds the limit\tfiles 清单不合法或超过上限
transfer id must be 32 hex characters\ttransfer id 必须是 32 位十六进制
respond_transfer is missing accept\trespond_transfer 缺少 accept
Accepting a transfer requires an absolute save_dir\t接受传输需要绝对 save_dir
transfer_policy is missing auto_accept\ttransfer_policy 缺少 auto_accept
save_dir is too long\tsave_dir 过长
send must be empty or 32 hex characters\tsend 必须为空或 32 位十六进制
receive must be empty or 32 hex characters\treceive 必须为空或 32 位十六进制
Previous\t上一页
Next\t下一页
Shortcut must contain English letters only (a–z)\t字母只能包含英文字母（a–z）
Phrase file\t短语文件
No phrases yet. Tap Add or import from a file.\t还没有短语。点右上角「添加」，或从文件导入。
Reading word list…\t正在读取词表…
No dictionaries imported yet.\t还没有导入词库。
Delete phrase "\t删除短语「
 phrases)\t 条）
Added \t新增 
Updated \t更新 
Import support: JSON / TSV / CSV / letter=phrase / letter space phrase; duplicate letters are replaced by the newly imported ones. Exported JSON can be imported again.\t导入支持 JSON / TSV / CSV / 字母=短语 / 字母 空格 短语；重复字母以新导入为准。JSON 导出可直接再导入。
The IME reloads immediately after saving (Windows = control-plane reload; Linux = addon reload); \t保存/导入后输入法立即重读（Windows = 控制面 reload；Linux = 重载 addon）；
Import failed: reached the limit (at most \t导入失败：达到上限（最多 
 phrases); \t 条）；合并后 
 phrases after merge; not imported\t 条，未导入
Import complete: added \t导入完成：新增 
 phrases, updated \t 条，更新 
 phrases; \t 条；
characters typed\t输入字母后上屏的内容
Count: \t条数：
Too large (over \t太大（超过 
 MB, not counted)\t MB，未数）
Downloading dictionary package\t正在下载词库包
The name "\t「
" cannot be represented in the disabled list (contains a comma or leading/trailing whitespace); rename the file first\t」这个名字在停用名单里表达不了（含逗号或首尾空白）；请先重命名文件
Save/import triggers an immediate reload (Windows = control-plane reload; Linux = addon reload); if not running, takes effect on next start. Config key DisabledDicts.\t保存/导入后输入法立即重读（Windows = 控制面 reload；Linux = 重载 addon）；没在跑时下次启动生效。配置键名 DisabledDicts。
No match\t无匹配
Open symbols\t打开符号
Open emoji\t打开表情
Quick places\t常用位置
Interface language: Chinese\t界面语言：中文
Interface language: English\t界面语言：英文
Stopped sharing (paired devices kept)\t已停止共享（已配对设备保留）
Symbols window still holds keyboard focus\t符号窗口仍持有键盘焦点
Symbols page SkipTaskbar\t符号页 SkipTaskbar
Symbols page commit\t符号页上屏
Symbols page search\t符号页搜索
Symbols page focus\t符号页焦点
Learning (remember chosen words)\t学习（记住选过的词）
Copy text and press the button below; whether remote content can be written to the local clipboard depends on desktop permission.\t复制文本后点下面的按钮；远端内容能否写入本机剪贴板取决于桌面授权。
Files are sent only to paired devices; remote content is written only to the clipboard and never pasted automatically.\t文件只发给已配对设备，远端内容只写剪贴板，不自动粘贴。
Discovering LAN devices… enable this feature on both devices to discover and connect automatically (multiple devices can be online at once); \t正在发现局域网设备…两边都开启本功能即可自动发现并连接（多台可同时在线）；
Pairing with \t与 
Normal/Basic packages need the speech engine first (about \t普通包/基础包需先下载语音引擎（约 
 MB), then the models.\t MB），再下载模型。
Could not read selected file (\t无法读取所选文件（
Enable \t启用 
 entries\t 条
 page\t 页
Delete phrase: \t删除短语：
Choose a .tsv to copy into the dictionary folder (\t选一个 .tsv 复制进词库目录（
); duplicates are renamed automatically (foo-2.tsv), never overwritten\t）；重名自动改名（foo-2.tsv），不会覆盖
Delete dictionary: \t删除词库：
Delete \t将从词库目录删除 
.tsv from the dictionary folder (cannot be undone). Continue?\t.tsv（不可恢复），确定吗？
Deleted dictionary: \t已删除词库：
Dictionary no longer exists: \t词库目录里已经没有：
Downloaded (\t已下载（
Downloading (\t下载中（
Basic package \t基础包 
Emoji \t表情 
Symbol \t符号 
Pairing with device \t与设备 
 did not complete\t 的配对未完成
Sending to \t发送到 
 failed\t 失败
Downloaded: \t已下载：
Unknown command\t未知命令
Text exceeds the 256 KiB limit\t文本超过 256 KiB 上限
Downloading: \t正在下载：
Small\t小
Medium\t中
Large\t大
Raw text\t原文
 — only the app version above.\t —— 只有上面的 App 版本。
Open-source credits\t开源致谢
Tap to expand: Rust/crates, dictionary data, platforms, emoji, speech, and LocalSend credits\t点击展开：Rust/crate、词库数据、平台框架、表情、语音与 LocalSend 致谢
Expand\t展开
Tap to open\t点按打开
Long-press Space to record; recognition runs entirely on-device. All three packages include the engine; the Full package bundles models, while Normal/Basic packages download models below.\t长按空格键录音，识别全部在本机完成。三档都内置引擎；完整包内置模型，普通/基础包在下方下载模型。
The first download includes about 0.6 MB VAD model\t首次下载附带约 0.6 MB 静音检测模型
Notification permission not granted: sharing still runs, but notifications are hidden\t未授予通知权限：共享仍会运行，但通知不可见
Share plain text between paired devices on the same LAN; off by default\t同一局域网内已配对设备之间共享纯文本；默认关闭
Transfer entry shown before the toolbar gear · files/folders/media/text/clipboard\t工具条齿轮前已显示传输入口 · 文件/文件夹/媒体/文本/剪贴板
Off by default; when enabled a transfer entry appears in the keyboard toolbar, sharing paired devices with the clipboard\t默认关闭；开启后键盘工具条出现传输入口，与剪贴板共用已配对设备
Restore default\t恢复默认
Auto-connect by default: same-version Opi devices pair and connect automatically when discovered; multiple devices can connect at once\t默认自动连接：发现到同版本 opi 设备后自动配对并建立会话，多台设备可同时连接
Pair manually\t手动配对
· Off by default; when enabled it syncs plain text and files only within the same LAN.\t· 默认关闭；开启后只在同一局域网同步纯文本/文件。
· New versions auto-pair by default (TOFU): discovery connects automatically and multiple devices can be online at once; older versions still verify a 6-digit code.\t· 新版本默认自动配对（TOFU）：发现即连接，多台设备可同时在线；旧版仍走 6 位数字核对。
· Remote content is written only to the local clipboard and never pasted automatically; clipboard content is not logged, and the state file stores only devices and switches.\t· 远端内容只写入本机剪贴板，不自动粘贴；不记录剪贴板内容，状态文件只存设备与开关。
Different numbers may indicate a man-in-the-middle attack; be sure to reject.\t数字不一致说明可能存在中间人，务必拒绝。
Cannot open target file\t打不开目标文件
Cannot open selected file\t打不开所选文件
Matches only on the English keyboard: phrases appear after typing the full letters\t只在英文键盘匹配：输入完整字母后出现短语
Supports JSON / TSV / CSV / letter=phrase / letter space phrase; duplicate letters use the newly imported value\t支持 JSON / TSV / CSV / 字母=短语 / 字母 空格 短语；重复字母以新导入为准
JSON includes a version and can be imported back as-is; TSV has one "letter⇥phrase" per line, suitable for spreadsheets.\tJSON 带版本号，可原样再导入；TSV 每行「字母⇥短语」，适合表格软件。
Unexpected end\t意外的结尾
Incomplete escape\t转义不完整
Incomplete \\\\u escape\t\\\\u 转义不完整
Installed · pinyin main dictionary / Traditional / stroke / Wubi / rare-character index\t已安装 · 拼音主词库 / 繁体 / 笔画 / 五笔 / 生僻字索引
Includes Traditional, stroke, Wubi and rare-character index (pinyin main dictionary is bundled)\t含繁体、笔画、五笔与生僻字索引（拼音主词库已随包提供）
Installed\t已安装
TSV dictionary files; system dictionaries are read-only, imported ones can be toggled and deleted\ttsv 词库文件；系统库只读，导入的可开关、可删除
Choose a TSV to copy into the dictionary folder and load (same name overwrites)\t选一个 tsv 拷进词库目录再装载（同名会覆盖）
Removed from both the engine and dictionary folder (cannot be undone). Continue?\t会从引擎和词库目录同时删除（不可恢复），确定吗？
‹  Privacy policy\t‹  隐私政策
No entries in the word list\t词表里没有词条
Master switch: on selects all, off clears all; fine-tune per pair below\t总开关：开 = 全勾、关 = 全不勾；下面是逐组微调
Suggest common continuations after committing a word (off by default)\t提交词语后联想常用续接词句（默认关闭）
Manage\t管理
Note: learning/dictionaries apply to the in-app engine instance; the settings page shares the same engine as the IME (Rust singleton).\t注：学习/词库作用于本应用内嵌引擎实例；设置页与输入法共享同一引擎（Rust 静态单例）。
No connected devices\t没有已连接的设备
Complete pairing above first; the other device must also enable transfer\t先在上方完成配对；对方也要打开传输功能
Selected\t已选
System picker, multiple selection\t系统选择器，可多选
Custom subfolder under public Download; empty = Download/opi\t公共 Download 下的自定义子目录；留空 = Download/opi
Subfolder, e.g. MyTransfer\t子目录，例如 我的传输
When enabled, transfers from paired devices are saved directly to the receive folder without confirmation each time\t开启后收到已配对设备的传输会直接保存到接收目录，不再逐次确认
Recent sends and receives; received files are saved under public Download/opi\t最近的发送与接收；接收文件保存到系统公共 Download/opi
Manifest has no SHA-256 (not verified; installation blocked)\t清单未提供 SHA-256（未校验，已阻止安装）
Install\t安装
　Input style\t　输入风格
　Mixed input entry\t　混输进入方式
Only applies to Wubi+Pinyin: with Z key entry, z-code words cannot be typed (as-is)\t只在「五笔拼音」时管用：z 键档下 z 码打不出来（如实）
　Candidate count\t　候选个数
　Enter key (when buffer is not empty)\t　回车键（缓冲非空时）
This version only stores the setting: desktop (fcitx5 / Windows) already follows it; Android Enter handling awaits wiring (until then Enter keeps existing behavior: select first candidate)\t本版只存设置：桌面端（fcitx5 / Windows）已按它走；Android 的回车要等接线（在此之前回车仍是既有行为：选首候选）
　Auto-commit unique 4-code\t　四码唯一自动上屏
Auto-commit when four codes are complete and there is only one candidate (multiple words with the same code are not auto-committed)\t打满四码且候选只有一个时自动上屏（同码多词不自动）
　Wubi dictionaries\t　五笔词库
(imported layers also participate in Wubi candidates)\t（导入层在五笔下同样参与候选）
Switch to Chinese\t切换到中文
Tap to switch\t选中即换
Multiple can be on; tap again to turn off\t可连开多个；再点一下关
Input mode \t输入模式 
，on\t，已开启
Show own stickers in emoji\t表情页显示自有
Pinyin 26-key\t拼音26键
English 26-key\t英文26键
Big 9-key\t拼音大9键
Stroke keyboard\t笔画键盘
Rare-character keyboard\t生僻字键盘
Pinyin Shuangpin\t拼音双拼
Off by default; when enabled a transfer entry appears before the toolbar gear\t默认关闭；开启后工具条齿轮前出现传输入口
Transfer icon shown in the toolbar · pair/remove in app settings\t工具条已显示传输图标 · 配对/移除请到应用设置
Select a paired connected device first\t请先选择一台已配对且已连接的设备
No paired devices; confirm the 6-digit pairing code in app settings first\t没有已配对设备；请先在应用设置里核对数字配对
LAN only · paired devices\t仅局域网 · 已配对设备
Connecting…\t连接中…
 · Pair in app settings\t · 请到应用设置页配对
System clipboard unavailable\t系统剪贴板不可用
Cannot create transfer staging directory\t无法创建传输缓存目录
Cannot create receive folder\t无法创建接收目录
Failed to respond to transfer\t答复传输失败
LAN clipboard sharing running\t局域网剪贴板共享运行中
Plain-text clipboard sharing between paired devices on the LAN\t局域网内已配对设备之间的纯文本剪贴板共享
No paired connected devices\t没有已配对且已连接的设备
Sending folder…\t正在发送文件夹…
Cannot read folder\t无法读取文件夹
A single file exceeds 2 GiB\t单个文件超过 2 GiB
Total size exceeds 8 GiB; send in batches\t总大小超过 8 GiB，请分批发送
No paired devices\t没有已配对设备
No files to send\t没有可发送的文件
Subfolder must be at most 80 characters\t子目录最多 80 个字符
Subfolder cannot contain . or ..\t子目录不能包含 . 或 ..
Download/opi/<subfolder>\tDownload/opi/<子目录>
JSON object missing , or }\tJSON 对象缺 , 或 }
JSON array missing , or ]\tJSON 数组缺 , 或 ]
Incomplete JSON escape\tJSON 转义未完成
Incomplete JSON \\\\u escape\tJSON \\\\u 不完整
Unterminated JSON string\tJSON 字符串未闭合
Invalid JSON literal\tJSON 非法字面量
Dictionary package\t词库包
Bundled · pinyin main dictionary / Traditional / stroke / Wubi / rare-character index\t随安装包提供 · 拼音主词库 / 繁体 / 笔画 / 五笔 / 生僻字索引
Phrases appear in the candidate bar after typing the complete letters\t输入完整字母后，候选栏出现对应短语
Phrases appear after typing these letters (case-insensitive)\t输入这些字母后出现短语（大小写不敏感）
Cross-device clipboard stopped\t已停止跨设备剪贴板
Clipboard switched off (file transfer keeps running)\t已关闭剪贴板开关（文件传输仍保持运行）
Cross-device transfer stopped\t已停止跨设备传输
Transfer entry disabled; clipboard sharing keeps running\t已关闭传输入口；剪贴板共享仍在运行
Device name\t设备名称
Cross-device clipboard error\t跨设备剪贴板错误
Cross-device clipboard and transfer stopped\t已停止跨设备剪贴板与传输
Remove paired device\t移除配对设备
Engine rejected the phrase list\t引擎拒绝了短语表
Update check timed out\t检测超时
Version endpoint has no usable version\t版本端点没有可用版本号
Redirect to non-HTTPS refused\t重定向到非 HTTPS，已拒绝
Unterminated string\t字符串未闭合
Input scheme / style / special habits; applies when pinyin method is Wubi\t输入方案 / 风格 / 特殊习惯；拼音方式选「五笔」时生效
Pure Wubi only returns table candidates; Wubi+Pinyin puts table and pinyin candidates in one list\t纯五笔只出码表候选；五笔拼音把码表与拼音候选并在一栏
Maximum candidates shown in the Wubi list\t五笔候选一栏最多显示几个
Unique 4-code auto-commit: on\t四码唯一自动上屏：开
Unique 4-code auto-commit: off\t四码唯一自动上屏：关
Wubi · select\t五笔 · 选择
The Wubi tables (86/98) ship with the installer as system dictionaries; import custom dictionaries via the Dictionaries section above\t五笔码表（86/98）随安装包分发，属系统库；导入自定义词库用上面的「词库」一节
The Wubi keycap shows the roots for each key; the top preview shows the main-root combination while typing (e.g. wq → 人 金).\t五笔键面显示每键字根；键入时顶部预览按主字根组合显示（如 wq → 人 金）。
Scheme \t方案 
Scheme set to \t方案切到 
: the table loads on next input-method start\t：码表在输入法下次启动时装载
Opi's dictionary is not installed — it only knows a few dozen common words now\t小欧的词典没装上 —— 现在只认得几十个常用词
Opi is awake — it remembers every word you choose\t小欧醒着 —— 你选的词它都记着
Opi is asleep — it does not learn words and does not go online\t小欧睡着了 —— 不记词，也不联网
Dictionary package verification failed (SHA-256 mismatch)\t词库包校验失败（SHA-256 不符）
Dictionary package download failed\t词库包下载失败
Bundled\t随包提供
Bundled · prepared automatically on first long-press of Space\t随安装包提供 · 首次长按空格自动准备
Send & receive\t发送与接收
Files/folders/media/text/clipboard go only to paired connected devices\t文件/文件夹/媒体/文本/剪贴板只发给已配对且已连接的设备
Choose a whole folder tree\t选择整棵目录树
Enter text to send\t输入一段文字发送
Send plain text from the current system clipboard\t发送当前系统剪贴板的纯文本
Sent to \t发送给 
From \t来自 
Download URL is not HTTPS; refused\t下载地址不是 HTTPS，已拒绝
Download task lost\t下载任务丢失
Download finished but file cannot be read\t下载完成但无法读取文件
No text in the clipboard\t剪贴板里没有文本
Clipboard content is too large and exceeds the import limit\t剪贴板内容过大，超过导入上限
Show Opi sticker category on the emoji page (hidden by default)\t在表情页显示小欧贴纸分类（默认隐藏）
Applies when pinyin method is Pinyin Shuangpin (six mainstream layouts)\t拼音方式选「拼音双拼」时生效（主流同款六套）
Type letters to quickly insert common phrases\t输入字母，快速上屏常用短语
Type letters to insert common phrases on the English keyboard\t输入字母，在英文键盘上屏常用短语
Export user words JSON\t导出词库 JSON
Copy to clipboard (format reserved for cloud sync)\t复制到剪贴板（为云同步预留格式）
Paste exported JSON (round-trips with Copy above, no file needed)\t粘贴导出的 JSON（与上面的复制闭环，不经文件）
Import user words JSON file\t导入词库 JSON 文件
Choose a user-word list file on the device\t选择设备上的用户词表文件
Import dictionary file\t导入词库文件
Failed to start\t启动失败
Clipboard switch is off; transfer mode still syncs plain text\t剪贴板开关关闭；传输模式仍会同步纯文本
Discovering LAN devices… enable transfer on both devices, or use manual IP probe in app settings.\t正在发现局域网设备…两边都打开传输，或用应用设置页的手动 IP 探测。
Files/folders/media require a paired connected device.\t文件/文件夹/媒体需要一台已配对且已连接的设备。
Received files are saved to public Download/opi; staged in app storage until import completes.\t接收文件保存到系统公共 Download/opi；导入完成前暂存在应用目录。
Hide keyboard\t收起键盘
Keyboard mode\t键盘模式
Engine unavailable (native library not loaded)\t引擎不可用（原生库未加载）
Clipboard engine is not running\t剪贴板内核未启动
Text is empty\t文本为空
Transfer engine is not running\t传输内核未启动
Send to all paired online devices\t发送给所有已配对且在线的设备
Trailing content after JSON\tJSON 末尾有多余内容
Unexpected end of JSON\tJSON 意外结束
For re-importing the same name file, it can overwrite\t（重新导入同名文件可覆盖）
Running · \t运行中 · 
No LAN IPv4\t无局域网 IPv4
Device: \t与「
 — verify this code on both devices; pair only if identical.\t」核对下面这组数字。两台设备显示完全相同才允许配对。
 — it will disconnect immediately; verify the numbers again to sync later.\t」将立即断开，之后需要重新核对数字才能再同步。
Removed device: \t已移除：
 · File \t · 文件 
Paired with \t已与 
File \t文件 
 successfully\t 配对
Remove "\t「
Cannot open system picker: \t无法打开系统选择器：
Cannot send: \t无法发送：
Unknown error\t未知错误
Sending \t正在发送 
 items…\t 项…
Cannot create folder: \t无法创建目录：
Already up to date (v\t已是最新版本 v
Saved, but the engine rejected it: \t已保存，但引擎未接受：
File exceeds \t文件超过 
Import failed: merged result exceeds the limit (at most \t导入失败：合并后达到上限（最多 
 phrases, currently \t 条，当前 
Imported, but the engine rejected it: \t已导入，但引擎未接受：
Downloaded · about \t已下载 · 约 
Not downloaded · about \t未下载 · 约 
 · Wi-Fi recommended\t · 建议 Wi-Fi
Ready · \t已就绪 · 
Entries exceed \t条目超过 
 (currently \t 个（当前 
), choose fewer files\t 个），请减少文件
Path is too long (over \t路径过长（超过 
 bytes): \t 字节）：
Duplicate path: \t存在重名路径：
A single file exceeds 2 GiB: \t单个文件超过 2 GiB：
JSON invalid character: \tJSON 非法字符 '
JSON invalid escape: \tJSON 非法转义 \\
JSON expected: \tJSON 期望 '
 has an invalid format\t 条格式不对
Phrase limit reached (at most \t短语达到上限（最多 
Entry \t第 
Response exceeds \t响应超过 
 KiB limit\t KiB 上限
Checking for updates…\t正在检查更新…
Cannot create temporary file: \t建临时文件失败：
Write failed: \t写盘失败：
Engine unavailable (\t引擎不可用（
 letter is too long (max \t字母过长（上限 
Trailing content (at position \t多余内容（位置 
Nesting too deep (max \t嵌套过深（上限 
 levels)\t 层）
Missing colon (at position \t缺少冒号（位置 
Missing comma or } (at position \t缺少逗号或 }（位置 
Missing comma or ] (at position \t缺少逗号或 ]（位置 
Invalid \\\\u escape: \t\\\\u 转义非法：
Unknown escape: \t未知转义 
Invalid number: \t非法数字：
Invalid value (at position \t非法值（位置 
)\t）
Imported \t已导入 
No app can open the link: \t没有能打开链接的应用：
Cannot open privacy policy: \t无法打开隐私政策：
Failed to start: \t启动失败：
 devices discovered · pair/remove in app settings\t 台设备 · 配对/移除请到应用设置
Input mode, current \t输入模式，当前 
, some enabled\t，有开启项
Skin \t皮肤 
JSON invalid escape: \tJSON 非法转义 
 row: \t 行：
Cannot start download: \t无法开始下载：
No app can open file: \t没有能打开该文件的应用：
System download failed: \t系统下载失败：
Failed to read downloaded file: \t读取下载文件失败：
Size check failed: expected \t大小校验失败：期望 
, actual \t，实际 
Cannot get downloaded file (task \t无法获取下载文件（任务 
Dictionary package size mismatch: \t词库包大小不符：
, expected \t，应 
Dictionary package is missing files: \t词库包缺文件：
 dictionary files failed to load\t 个词库文件装载失败
Maybe not valid TSV: \t可能不是有效的 tsv：
 (system)\t（系统）
Cannot change "\t改不了「
": engine rejected it\t」：引擎拒绝
Imported "\t已导入「
Deleted: \t删除：
Import applied, but saving failed (will be lost after restart): \t导入已生效，但保存失败（重启后会丢）：
JSON invalid escape: \\\\\tJSON 非法转义 \\\\
, on\t，已开启
Line \t第 
Imported dictionary: \t已导入词库：
JSON invalid character: '\tJSON 非法字符 '
JSON expected: '\tJSON 期望 '
JSON invalid escape: \\\tJSON 非法转义 \\
should be [letter, phrase]\t应为 [字母, 短语]
has an invalid format\t格式不对
letter and phrase must both be strings\t字母和短语都必须是字符串
letter cannot be empty\t字母不能为空
letter must contain English letters only\t字母只能是英文字母
letter is too long (max \t字母过长（上限 
phrase cannot be empty\t短语不能为空
Invalid unicode escape: \t\\u 转义非法：
Discovered \t已发现 
Extra dictionaries not installed · about \t扩展词库未安装 · 约 
Includes pinyin main dictionary, Traditional, stroke, Wubi and rare-character index\t含拼音主词库、繁体、笔画、五笔与生僻字索引
Not loaded\t未加载
 entries)\t 条）
Key must be a string (at position \t键必须是字符串（位置 
Not installed · about \t未安装 · 约 
Transferred \t已传 
Downloading · \t下载中 · 
Installing…\t正在安装…
Sync plain-text clipboard over the same LAN: LAN discovery + encrypted sessions. Off by default; \t同一局域网内同步纯文本剪贴板：局域网发现 + 加密会话。默认关闭；
both ends must show the same 6-digit confirmation code when pairing. Remote content is written only to the clipboard and never pasted automatically.\t配对时两端必须显示同一个 6 位确认码。远端内容只写入剪贴板，不自动粘贴。
No devices found yet. Make sure both devices are on the same LAN and have this switch on; \t还没有发现设备。确认两台设备在同一局域网、都已开启本开关；
macOS 15+ requests Local Network permission on first listen.\tmacOS 15+ 首次监听时会请求本地网络权限。
Send and receive files, folders, media, text, and plain-text clipboard over the same LAN.\t同一局域网内收发文件、文件夹、媒体、文本和纯文本剪贴板。
Sent only to paired/trusted online devices; pairing codes must match on both ends. Off by default.\t只发给已配对/已信任且在线设备；配对码要两端一致。默认关闭。
Choose folder…\t选择目录…
`;
