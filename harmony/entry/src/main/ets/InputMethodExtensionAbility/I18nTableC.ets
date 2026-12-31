// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

// 设置/关于页翻译表（从 I18n.ets 拆出守 500 行门禁；同步 shared/i18n/en-zh.tsv）。
export const I18N_TABLE_C: string = `Text sent\t已发送文本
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
Basic package\t基础包
Unrecognized version information from the site\t站点返回的版本信息无法识别
Failed to prepare the built-in voice model: \t内置语音模型准备失败：
Voice model download failed: \t语音模型下载失败：
Incomplete download: \t下载不完整：
bytes\t字节
Model checksum failed (SHA-256 mismatch)\t模型校验失败（SHA-256 不符）
Built-in model failed verification\t内置模型校验失败
Built-in model installation verification failed\t内置模型安装后校验失败
Verification failed after download\t下载后校验失败
Receive transfers by default\t默认接收
Automatically accept transfers from paired devices and save to the receive folder\t自动接收已配对设备发来的传输并保存到接收目录
Export failed; clipboard unchanged\t导出失败，未修改剪贴板
Loading…\t正在加载…
Loading phrases, please wait\t正在加载短语，请稍候
Local device name\t本机设备名称
Nearby devices see this name: \t附近设备看到的名字：
 (Chinese, English letters, digits, - － _ ＿)\t（中文、英文字母、数字、- － _ ＿）
Restored system default device name\t已恢复系统默认设备名
Device name saved: \t设备名已保存：
Turning off cross-device transfer…\t正在关闭跨设备传输…
Cross-device transfer disabled\t已关闭跨设备传输
Starting cross-device transfer…\t正在启动跨设备传输…
Switch saved; host is not running. Tap “Start host” to retry\t开关已保存；宿主未运行，点「启动宿主」重试
Enabled: can send files/text; clipboard text syncs automatically only with trusted devices\t已开启：可发送文件/文本；剪贴板文本仅在有已信任设备时自动同步
Host did not accept the enable command\t宿主未接受开启命令
Starting host…\t正在启动宿主…
Host start timed out; check that the app can be launched from the command line\t宿主启动超时；请确认应用能从命令行启动
Host is running and following the switch\t宿主已运行，正在跟随开关
Pairing started; verify the 6-digit code on both devices\t已发起配对；请核对两台设备上的 6 位数字
Pairing command was not delivered to the host\t配对命令未送达宿主
Pairing confirmation was not delivered to the host\t配对确认未送达宿主
Trust revoked for this device\t已撤销该设备的信任
Revoke command was not delivered to the host\t撤销命令未送达宿主
No text in the local clipboard\t本机剪贴板里没有文本
Sent \t已发送 
 characters (content not shown or logged)\t 字（内容不显示、不记录）
Send failed: host is not running\t发送失败：宿主未运行
Enable cross-device transfer\t开启跨设备传输
Off by default. When enabled, files/folders/media/text can be sent to paired devices; text copied on this device syncs automatically only with trusted devices. Remote content is written only to the local clipboard and is never pasted automatically. Config key ClipEnabled\t默认关闭。开启后可向已配对设备发送文件/文件夹/媒体/文本；本机复制的文本只在有已信任设备时自动同步。远端内容只写入本机剪贴板，不会自动粘贴。配置键名 ClipEnabled
Host is not running. The clipboard core lives in the status-bar daemon (\`--statusbar\`); this settings window does not start the core itself.\t宿主未运行。剪贴板内核挂在状态栏常驻进程里（\`--statusbar\`），设置窗自己不开内核。
Start host\t启动宿主
Not found\t未找到
 · LAN address: \t · 局域网地址：
 · discovery packets: \t · 发现报文 
 sent / \t 发 / 
 received\t 收
 · listen mode: \t · 监听方式：
manual (Wayland)\t手动（Wayland）
polling\t轮询
Switch saved; the host will follow within 1 second.\t开关已保存，宿主将在 1 秒内跟随。
Manual send (Wayland)\tWayland 手动发送
GNOME/Wayland does not allow background processes to monitor the clipboard globally, so there is no automatic send here. Copy text and press the button below; whether remote content can be written to the local clipboard depends on desktop permission.\tGNOME/Wayland 不允许后台进程全局监听剪贴板，所以这里没有自动发送。复制文本后点下面的按钮；远端内容能否写入本机剪贴板取决于桌面授权。
Once the host is running, devices found on the same LAN will be listed here.\t宿主运行后，这里会列出同一局域网内发现的小欧设备。
Probe sent; an online peer will appear under Nearby devices\t已发送探测；对方在线会出现在「已发现设备」
Probe command was not delivered to the host\t探测命令未送达宿主
Turn the switch off and release the listener. Paired devices keep their trust and work again when you turn it back on.\t关闭开关并释放监听。已配对设备仍保留信任，重新开启后可直接使用。
· Off by default; when enabled it communicates only on the LAN (LAN discovery + encrypted sessions).\t· 默认关闭；开启后只在局域网内通信（局域网发现 + 加密会话）。
· New versions auto-pair by default (TOFU): discovery connects automatically and multiple devices can be online at once; older versions still verify a 6-digit code. Files are sent only to paired devices; remote content is written only to the clipboard and never pasted automatically.\t· 新版本默认自动配对（TOFU）：发现即连接，多台设备可同时在线；旧版仍走 6 位数字核对。文件只发给已配对设备，远端内容只写剪贴板，不自动粘贴。
· Received files are saved to Downloads/opi by default; choose a folder or enter an absolute path under “Receive folder”; clipboard content is never recorded and the state file stores only devices and switches.\t· 接收文件默认保存到 Downloads/opi，可在「接收目录」里选目录或手填绝对路径；不记录剪贴板内容，状态文件只存设备与开关。
· The Windows installer adds a program-scoped inbound firewall rule for opi.exe covering all network types (LAN discovery and encrypted sessions).\t· Windows 安装器会为 opi.exe 添加覆盖全部网络类型的程序入站规则（局域网发现与加密会话）。
With \t与 
 pairing\t 配对
 · online\t · 在线
 · offline\t · 离线
 · trusted\t · 已信任
 · unpaired\t · 未配对
Select a paired online device first\t请先选择一台已配对且在线的设备
The selected device is offline; choose another device\t选中的设备不在线，请重新选择设备
Submitted \t已提交 
 items / \t 项 / 
Accepted, saved to \t已接受，保存到 
Receive command was not delivered to the host\t接收命令未送达宿主
Reject command was not delivered to the host\t拒绝命令未送达宿主
Cancel command was not delivered to the host\t取消命令未送达宿主
Cannot open folder: \t无法打开文件夹：
Files/folders/media go to the selected paired device; text and clipboard go to all trusted devices by default; turn on “selected device only” to exchange only with the selected device. Up to \t文件/文件夹/媒体发给选中的已配对设备；文本与剪贴板默认发给所有已信任设备，打开“只和选中设备收发”后只与选中设备互通。单次最多 
 items, 2 GiB per file, 8 GiB total.\t 项、单文件 2 GiB、总计 8 GiB。
Receive folder\t接收目录
“Receive (default folder)” saves here; leave empty for Downloads/opi. “Choose folder and receive” can still override the location for a single transfer.\t「接收（默认目录）」保存到这里；留空用 Downloads/opi。「选择目录接收」仍可只给这一次传输临时改落点。
Absolute path; leave empty for Downloads/opi\t绝对路径，留空用 Downloads/opi
Restored default receive folder\t已恢复默认接收目录
Restore default folder\t恢复默认目录
Receive folder saved: \t接收目录已保存：
Default receive is on\t已开启默认接收
Default receive is off\t已关闭默认接收
Receive by default: transfers from paired devices are saved to the receive folder without confirmation each time\t默认接收：已配对设备的传输直接保存到接收目录，不逐次确认
Receive by default ✓\t默认接收 ✓
Send target\t发送目标
Not selected\t未选择
Currently sending to: \t当前发送到：
No paired online devices. Complete pairing above first.\t没有已配对且在线的设备。请先在上方完成配对。
Send/receive text/clipboard with selected device only ✓\t只和选中设备收发文本/剪贴板 ✓
Any files, multiple selection\t任意文件，可多选
Whole directory tree\t整棵目录树
Photos / videos\t照片 / 视频
Images and videos only, multiple selection\t只接受图片和视频，可多选
Text to send\t要发送的文本
Text sent to trusted devices (content not shown or logged)\t文本已发送给已信任设备（内容不显示、不记录）
Send failed: host is not running or device disconnected\t发送失败：宿主未运行或设备未连接
Clipboard text sent\t剪贴板文本已发送
Clear command was not delivered to the host\t清除命令未送达宿主
Waiting for the other device to accept…\t等待对方接收…
The other device is requesting to send the above; verify the source before receiving.\t对方请求发送以上内容；请确认来源后接收。
Receive (default folder)\t接收（默认目录）
Choose folder and receive\t选择目录接收
Send · \t发送 · 
Receive · \t接收 · 
transferred \t已传 
Transferring \t传输中 
Saved to \t已保存到 
(unknown folder)\t（未知目录）
Failed: \t失败：
Unknown reason\t未知原因
Sent\t已发送
Received\t已接收
The other device is waiting for you to accept\t对方正在等待你接收
No transfer history yet\t暂无传输记录
Release to send this category\t松开鼠标，发送这一分类
Drop here or click to choose\t拖到这里，或点击选择
Dropped content does not match the “\t拖入内容不符合「
” category\t」分类
Home\t主页
Desktop\t桌面
Documents\t文档
Pictures\t图片
Videos\t视频
Music\t音乐
Disk \t磁盘 
Path\t路径
Go\t前往
Invalid path\t路径无效
Folder does not exist: \t目录不存在：
Read failed: \t读取失败：
Reading folder…\t正在读取目录…
This folder is empty\t这个文件夹是空的
↑ Up\t↑ 上一级
Multiple selection; click a folder to open\t可多选；单击文件夹进入
Shows images/videos only; multiple selection\t只显示图片/视频；可多选
Open the target folder, then choose at bottom right\t进入目标文件夹后点右下角选择
Choose this folder\t选择此文件夹
Choose photos / videos\t选择照片 / 视频
Choose folder\t选择文件夹
Selected \t已选 
Send selected \t发送所选 
Current send target\t当前发送目标
Selected ✓\t已选 ✓
No files selected\t未选择任何文件
Invalid path\t路径不合法
Invalid path: \t路径不合法：
Only absolute paths can be sent: \t只能发送绝对路径：
Duplicate paths selected\t选择了重复路径
Path list is too large; choose fewer items\t路径清单过大，请减少选择
At most \t一次最多 
 items; choose fewer\t 项，请减少选择
Exceeds the \t超过 
 item limit (folders are counted recursively); not sent\t 项上限（文件夹会递归计数），未发送
A single file exceeds the 2 GiB limit; not sent\t单个文件超过 2 GiB 上限，未发送
Total size exceeds the 8 GiB limit; not sent\t总大小超过 8 GiB 上限，未发送
Invalid folder path format\t目录路径格式不正确
Enter an absolute path, e.g. D:\\Receive or /home/me/Receive\t请填绝对路径，例如 D:\\接收 或 /home/me/接收
This path is not a folder\t该路径不是文件夹
Cannot read: \t无法读取：
Cannot read folder: \t无法读取文件夹：
Symbolic links are not supported: \t不支持符号链接：
Receive by default\t默认接收
 items\t 项
General\t常规
Off: stop counting word frequency; learned words remain (use Clear user words below to delete them)\t关掉后不再累计词频；已学的词仍在（用下面「清空用户词」删除）
Auto-convert ，。、 and paired quotes (independent of the full-width switch)\t，。、 与成对引号的自动转换（与全角开关相互独立）
Initials: nh → 你好, zg → 中国\t声母缩写：nh → 你好、zg → 中国
Show Opi stickers category on the emoji page (hidden by default); tapping still copies the GIF/PNG image\t在表情页显示小欧贴纸分类（默认隐藏）；点选仍复制 GIF/PNG 图片
Adjacent-key typos, extra or missing letters still produce candidates (e.g. nihap → nihao); config key Correction\t相邻键错按 / 多打 / 少打一个字母也能出候选（如 nihap → nihao）；配置键名 Correction
Full pinyin (type the full syllable sequence) or Shuangpin (one key per final; see the table); config key PinyinMethod\t全拼（打完整拼音）或双拼（一键一韵母，键位见表）；配置键名 PinyinMethod
Shuangpin layout (applies when Pinyin method is Shuangpin); config key ShuangpinLayout\t双拼布局（拼音方式选「双拼」时生效）；配置键名 ShuangpinLayout
Modifier combos (Shift+letter) and long-press do not trigger; config key ShiftToggle\t组合键（Shift+字母）与长按不触发；配置键名 ShiftToggle
Fixed hotkeys (not editable yet)\t固定热键（暂不可改）
Hotkeys are handled in the input-method plugin; this window only displays them. Changing them currently requires code changes and recompiling the plugin.\t热键判在输入法插件里，本窗只展示。要改键位目前得改代码（改完重新编译插件）。
Shift tap\tShift 轻按
Symbols panel (conflicts with editor Redo; known issue)\t符号大全（与编辑器「重做」冲突是已知项）
11 solid colours + 19 dynamic skins: solid skins change colours only; dynamic skins change illustration and colours together; the candidate window and status bar follow within 1 second, and clicking the status-bar logo cycles them in order.\t11 款纯色 + 19 套动态皮肤：纯色只换配色，动态插画与配色一起换；候选窗 / 状态栏 1 秒内跟随，状态栏 logo 单击也会按顺序循环。
11 solid colours + 19 dynamic skins: solid skins change colours only; dynamic skins change illustration and colours together; also written to the global fcitx5 theme, and clicking the status-bar logo cycles them in order.\t11 款纯色 + 19 套动态皮肤：纯色只换配色，动态插画与配色一起换；同时写入 fcitx5 的全局主题，状态栏 logo 单击也会按顺序循环。
Applies to the Opi candidate window (pinyin / candidates / numbers / paging): small = base ×0.83, medium = base, large = base ×1.17; follows within 1 second after saving (status-bar font size unchanged).\t作用于小欧候选窗（拼音 / 候选 / 序号 / 页码）：小 = 基准 ×0.83、中 = 基准、大 = 基准 ×1.17；保存后 1 秒内跟随（不改变状态栏字号）。
Changes the fcitx5 candidate panel (classicui) font, affecting all input methods: small = Sans 10 (fcitx5 default), medium = Sans 12, large = Sans 14. The choice is written to the Font= line in fcitx5's classicui.conf (default path ~/.config/fcitx5/conf/classicui.conf; written only when this setting changes, overwriting any manual edit).\t改的是 fcitx5 候选面板（classicui）的字体，对所有输入法生效：小 = Sans 10（fcitx5 默认）、中 = Sans 12、大 = Sans 14。选择写进 fcitx5 的 classicui.conf 的 Font= 行（缺省路径 ~/.config/fcitx5/conf/classicui.conf；只在改这一档时写，那时会把手改的那行盖回）。
Turning it off hides the whole bar (the process keeps running; turn it back on to show it); once hidden you cannot reach settings from the bar — use “Opi Input Method” in the app menu to return here\t关掉整条隐藏（进程还在跑，拨回来就出现）；隐藏后就点不到条上的设置了，要回来用应用菜单里的「小欧输入法」再进本页
Current \t当前 
。Uniformly scales all buttons on the bar (including en/pro, en26 keycaps) and their spacing; base 30dp (Windows multiplies by \t。统一调整条上所有按钮（含 en/pro、en26 键帽）及其间距，基准 30dp（Windows 另乘 
 compact factor); config key StatusBarScale.\t 的紧凑系数）；配置键名 StatusBarScale。
The status bar is a separate process that polls every second; changes usually apply in 1–2 seconds without restarting.\tThe status bar is a separate process that polls every second; changes usually apply in 1–2 seconds without restarting.
These switches are stored in the config file (Linux = fcitx5 addon config, Windows = settings.ini). ⚠️ Whether fcitx5's own config tool clears these keys when saving other options is unverified.\t这些开关存在配置文件里（Linux = fcitx5 addon 配置，Windows = settings.ini）。⚠️ 用 fcitx5 自带配置工具改别的选项并保存时，这些键会不会被它清掉未经验证。
22 categories, 12×6 per page, swipe left/right to page; tapping inserts the symbol into the focused field\t22 类目、12×6 一页、左右滑动翻页；点一下就把符号插进当前输入框
Common OpenMoji groups (smileys/people/animals/plants/…/symbols); tap the category bar to jump, tap an emoji to insert\tOpenMoji 常用分组（笑脸/人物/动物/植物/…/符号）；点分类条跳组，点表情上屏
Inserting requires a focused input field in the current app (Linux via fcitx5, Windows via TSF); when nothing is focused, the page shows the failure reason.\t上屏要求当前应用里有焦点输入框（Linux 经 fcitx5，Windows 经 TSF）；When nothing is focused, the page shows the failure reason.
The emoji table is shared with the engine (data/raw/emoji.tsv, copied at build time); symbol tables are in /usr/share/opi/.\t表情表与引擎同一份（data/raw/emoji.tsv，构建期拷进程序）；符号表见 /usr/share/opi/。
This window lists only switches the engine actually supports (Common / Keys / Appearance / Status bar / Symbols & emoji / Dictionaries). Search, cloud dictionaries, and key customization will be added once the engine supports them.\t本窗只列引擎真的支持的开关（常用 / 按键 / 外观 / 状态栏 / 符号与表情 / 词库）。搜索、云词库、按键自定义那些页要等引擎支持了再加。
Emoji data OpenMoji (CC BY-SA 4.0) · Kaomoji rime_kaomoji_dict (MIT) · Opi stickers/icons are proprietary project assets; commercial use requires a license\t表情数据 OpenMoji（CC BY-SA 4.0）· 颜文字 rime_kaomoji_dict（MIT）· 小欧贴纸/图标为项目专有资产，商业使用需授权
Current version: v\t当前版本：v
Opi\t小欧
Settings\t属性设置
Back to basics: a multi-platform input method for everyone\t回归本质、人人可用的多端输入法
New version available v\t发现新版本 v
Config file: \t配置文件：
; fcitx5: \t；fcitx5：
; candidate font size written to classicui.conf and reloaded\t；候选字号已写入 classicui.conf 并重载
; candidate font size written to classicui.conf, but fcitx5 reload could not be notified (not running? restart the input method to apply)\t；候选字号已写入 classicui.conf，但没能通知 fcitx5 重载（它没在跑？重启输入法后生效）
; candidate font size saved; the candidate window will follow within 1 second\t；候选字号已保存，候选窗将在 1 秒内跟随
; candidate window and status bar will follow the new skin within 1 second\t；候选窗与状态栏将在 1 秒内跟随新皮肤
Save failed: \t保存失败：
 (see status-bar crash log for details)\t（详见状态栏崩溃日志）
Saved; input method notified to reload (in effect immediately)\t已保存；已通知输入法重载（立即生效）
Saved and fcitx5 notified to reload (in effect immediately)\t已保存并通知 fcitx5 重载（立即生效）
Saved; takes effect on Windows on the next input-method activation\t已保存；Windows 侧在输入法下一次激活时生效
Saved to file, but fcitx5 reload could not be notified (not running? restart the input method to apply)\t已保存到文件；但没能通知 fcitx5 重载（它没在跑？重启输入法后生效）
The Wubi tables ship with the installer; both 86 (older) and 98 (newer) are included. The same key sequence maps to different characters, so use whichever plan you prefer. Config key WubiPlan\t五笔码表随安装包分发，两套并存：86（老版本）与 98（新版本）。同一串键在两边对应的字不同，选哪套用哪套。配置键名 WubiPlan
Pure Wubi: candidates come only from the Wubi table. Wubi+Pinyin (mixed): table and pinyin candidates share one list; key strings that match both are ranked by the same score. Config key WubiStyle\t纯五笔：候选只来自五笔码表。五笔拼音（混输）：码表候选与拼音候选并在一栏，两边都像的键串按同一套分数排。配置键名 WubiStyle
Mixed input entry\t混输进入方式
Only applies when input style is Wubi+Pinyin: Direct letters = the letter string is queried on both sides; Z key = a z-prefixed segment is parsed as pinyin (trade-off: in mixed mode with Z key, z-code words cannot be typed). Config key WubiMixedEntry\t只在输入风格 =「五笔拼音」时管用：直接字母 = 字母串两边都查；z 键 = z 开头那段按拼音解（代价：混输 + z 键档下 z 码打不出来）。配置键名 WubiMixedEntry
Special habits\t特殊习惯
Auto-commit when four codes are complete and there is only one candidate (multiple words with the same code are not auto-committed, leaving the choice to you); config key WubiAutoCommit\t打满四码且候选只有一个时自动上屏（同码多词不自动，留给你选）；配置键名 WubiAutoCommit
Enter key (when the buffer is not empty); config key WubiReturn\t回车键（缓冲非空时）；配置键名 WubiReturn
This version only stores this setting: Enter behavior takes effect once each client routes it (before that, Enter keeps each client's existing behavior).\t本版只存这个设置：回车行为要等各端路由接上它才生效（接线前回车仍是各端既有行为）。
Candidate count (maximum candidates shown in the Wubi list); config key WubiCandidateLimit\t候选个数（五笔候选一栏最多显示几个）；配置键名 WubiCandidateLimit
Settings take effect immediately after saving (Windows = control-plane reload; Linux = reload addon); if the input method is not running, they apply on next start. Tables ship with the installer (two files in data/generated/).\t设置保存后输入法立即重读（Windows = 控制面 reload；Linux = 重载 addon）；输入法没在跑时下次启动生效。码表随安装包分发（data/generated/ 的两张）。
On-device offline recognition; audio is processed in memory only, never written to disk or recorded. On by default (config key SpeechEnabled).\t本地离线识别；音频只在内存中处理，不落盘、不记录正文。默认开启（配置键 SpeechEnabled）
Bundled; no download needed.\t已随包提供，无需下载。
Voice input enabled: use the status-bar microphone to start/stop.\t语音输入已开启：用状态栏话筒开始/停止。
The engine follows the input mode: Chinese/Traditional uses SenseVoice; English Pro uses Whisper, other English uses SenseVoice. Switching mode switches the engine; Chinese is the default.\t引擎跟随输入模式：中文/繁体用 SenseVoice；英文专业用 Whisper，其它英文用 SenseVoice。切换模式即切换引擎；默认中文。
Downloaded and ready to use.\t已下载，可直接使用。
Included in the installer\t安装包已内置
Download failed: \t下载失败：
Download speech engine (about \t下载语音引擎（约 
 MB)\t MB）
Model folder: \t模型目录：
License: \t许可：
About \t约 
Bundled; no download needed\t已随包提供，无需下载
Verify / redownload\t校验 / 重新下载
Downloading \t下载中 
Preparing download…\t准备下载…
Download cancelled\t已取消下载
Checking \t检查 
Downloading \t下载 
Download complete, SHA-256 verified\t下载完成，SHA-256 校验通过
HTTPS is required: \t只允许 HTTPS：
Size mismatch: expected \t大小不符：期望 
, received \t，收到 
SHA-256 mismatch\tSHA-256 不符
Auto\t自动
English (high accuracy)\tEnglish（高精度）
Chinese / mixed Chinese-English short phrases, fast on-device\t中文 / 中英混合短句，本地快速
English high accuracy; good for longer sentences. For short phrases under 15 seconds, Auto is recommended\t英文高精度；适合长句，15 秒内短句建议用自动
FunASR Model Open Source License v1.1 (attribution required for redistribution)\tFunASR Model Open Source License v1.1（分发需保留署名）
MIT (OpenAI Whisper weights)\tMIT（OpenAI Whisper 权重）
The three packages all include the speech engine; the Full package also bundles two models (extracted on first use), while Normal/Basic packages download models here with per-file SHA-256 verification. SenseVoice is about \t三档都内置语音引擎；完整包还内置两套模型（首次使用解压），普通/基础包在设置里下载模型，逐文件校验 SHA-256。SenseVoice 约 
 MB, Whisper is about \t MB，Whisper 约 
 MB (both include VAD).\t MB（均含 VAD）。
VAD: Silero (MIT). Whisper weights: MIT (OpenAI). sherpa-onnx runtime: Apache-2.0.\tVAD：Silero（MIT）。Whisper 权重：MIT（OpenAI）。sherpa-onnx 运行时：Apache-2.0。
Starting download \t开始下载 
 (about \t（约 
Failed to read component list (network unavailable)\t无法读取组件清单（网络不可用）
Component list is missing \t组件清单缺少 
; update the site manifest first\t，请先更新站点清单
Component list is missing SHA-256\t组件清单缺少 SHA-256
Component list is missing file size\t组件清单缺少文件大小
File is too large\t文件超长
File size mismatch: \t文件大小不符：
SHA-256 verification failed\tSHA-256 校验失败
Speech engine file is empty: \t语音引擎文件为空：
Speech engine package is incomplete; missing \t语音引擎包不完整：缺 
Built-in model is incomplete: reinstall the Full package, or download models under Settings → Speech\t内置模型不完整：请重新安装完整包，或在设置 → 语音下载模型
Failed to prepare built-in model: \t准备内置模型失败：
Settings → Speech\t设置 → 语音
When enabled, recognized first: typing the complete letter sequence on the Chinese keyboard puts phrases at the top of candidates\t打开后优先识别：输入完整字母时，短语排在候选最前
When enabled, recognized first: typing the complete letter sequence on the English keyboard puts phrases at the top of candidates\t打开后优先识别：英文键盘输入完整字母时，短语排在候选最前
Exported: \t已导出：
Export failed: \t导出失败：
Reading…\t正在读取…
Import failed: \t导入失败：
Import failed, not saved: \t导入失败，未保存：
Total \t共 
, \t，
Per page \t每页 
Page number \t第 
 / \t / 
Takes effect on the next start/activation when the input method is not running. File: \t没在跑时下次启动/激活生效。文件：
Duplicate letters are replaced by the newly imported ones. Exported JSON can be imported again.\t重复字母以新导入为准。JSON 导出可直接再导入。
Delete this phrase (cannot be undone)?\t将删除这条短语（不可恢复），确定吗？
e.g. dz (case-insensitive, up to 32)\t如 dz（大小写不敏感，最多 32 个）
Shortcut max \t字母最多 
 characters\t 个
The code "\t字母「
" is already used by another phrase\t」已被其它短语使用
Reached the limit (at most \t达到上限（最多 
Unreadable\t读不了
Opi dictionaries (*.tsv)\t小欧词库 (*.tsv)
Distributed with the installer and read-only; entry count is managed by the input-method engine and hidden here when unreadable.\t随安装包分发，不可改；条数由输入法引擎管，本窗读不到就不显示。
(active)\t（已生效）
(input method not running; applies on next start)\t（输入法未运行，下次启动生效）
No writable directory\t没有可写的目录
The file is already in the dictionary folder: \t该文件已在词库目录里：
Dictionary imported: \t已导入词库：
Delete dictionary "\t删除词库「
"?\t」
 will be deleted from the dictionary folder (cannot be undone). Continue?\t将从词库目录删除 $name.tsv（不可恢复），确定吗？
Dictionary deleted: \t已删除词库「
Dictionary is no longer in the folder: \t词库目录里已经没有「
Source file does not exist or is not a regular file: \t源文件不存在或不是普通文件：
Only .tsv dictionary files are supported: \t只支持 .tsv 词库文件：
Basic package dictionaries\t基础包词库包
Downloaded: pinyin main dictionary / Traditional / stroke / Wubi / rare-character index (restart input method to apply).\t已下载：拼音主词库 / 繁体 / 笔画 / 五笔 / 生僻字索引（重开输入法生效）。
This package already includes all dictionaries; no download needed.\t当前安装包已带全部词库，无需下载。
The Basic package contains only app code without dictionaries. Download is about \t基础包只有 app 代码，不随包任何词库。下载约 
 MB, extracted to \t MB，解压到 
; restart the input method to apply.\t，重开输入法生效。
Download dictionary package (includes pinyin main dictionary)\t下载词库包（含拼音主词库）
Tap a symbol to insert; swipe left/right to page\t点符号上屏；左右滑动翻页
No matching symbols\t没有匹配的符号
No matching emoji\t没有匹配的表情
No category data\t没有类目数据
Checking glyph coverage…\t正在检查字形…
No displayable glyphs for this category on this device\t这一类在本机没有可显示的字形
Hot update package: close Opi and extract over the app folder in the install directory (needs sudo on Linux); download only, no automatic replacement.\t热更新包：关闭小欧后解压覆盖安装目录的 app 文件夹（Linux 需 sudo）；只下载，不自动替换。
Go to downloads: \t前往下载页：
Downloading \t正在下载
, \t：
Verifying \t正在校验 
 SHA-256…\t 的 SHA-256…
SHA-256 verified\tSHA-256 校验通过
Manifest has no SHA-256 (not verified; opening blocked; wait for the manifest checksum and download again)\t清单未提供 SHA-256（未校验，已阻止打开；请等清单补全校验值后重下）
SHA-256 verification failed (file will not be kept)\tSHA-256 校验失败（文件不会保留）
Show in folder\t在文件夹中显示
Download failed (\t下载失败（
): \t）：
Downloading…\t下载中…
Missing a valid SHA-256; download refused\t缺少有效 SHA-256，已拒绝下载
Missing a valid SHA-256; downloaded file deleted\t缺少有效 SHA-256，已删除下载文件
SHA-256 verification failed; downloaded file deleted\tSHA-256 校验失败，已删除下载文件
Cannot reach the update server (network unavailable?)\t连不上更新服务器（网络不可用？）
No recognizable version information on the site\t站点上没有可识别的版本信息
Internal error: \t内部错误：
Invalid server response\t服务器响应无效
Update check timed out\t检查更新超时
Logo and drag handle; click to switch to the next skin\t品牌标识兼拖动把手；单击换下一款皮肤
Same path as tapping Shift (opi-ctl lang)\t与 Shift 轻按同一条通路（opi-ctl lang）
Chinese/English punctuation toggle (calls opi-ctl)\t中英文标点切换（调 opi-ctl）
Click to start recording, click again to stop; commits a segment every 3 seconds, content is not logged\t点击开始录音，再点停止；每 3 秒自动上屏一段，正文不记录
Simplified ⇄ Traditional (calls opi-ctl)\t简 ⇄ 繁（调 opi-ctl）
English 26-key: normal outputs letters only ⇄ Pro looks up the dictionary (English mode only; opi-ctl englishpro)\t英文26键：普通只输出字母 ⇄ 专业查单词库（仅英文输入法；opi-ctl englishpro）
Pinyin → Wubi → English 26-key cycle; on failure keeps the current state and reports it\t拼音 → 五笔 → 英文26键循环一次；失败保持原档并报一句
Full-width ⇄ Half-width (calls opi-ctl)\t全角 ⇄ 半角（调 opi-ctl）
Virtual keyboard window: keys are injected into the system (pass through the input method as usual)\t虚拟键盘窗：按键注入系统（会照常流经输入法）
Symbols page entry\t符号页入口
Open this settings window\t打开本设置窗
Project\t项目
Opi (Open People Input) source code is open-sourced under the MIT license; dictionary data and visual assets are distributed under their respective licenses.\t小欧输入法（opi）源代码以 MIT 许可开源；词库数据与视觉资产按各自许可分发。
Rust and open-source crates\tRust 与开源 crate
Rust language, standard library, and Cargo toolchain (The Rust Project and contributors)\tRust 语言、标准库与 Cargo 工具链（Rust 项目及其贡献者）
serde / serde_json (data serialization)\tserde / serde_json（数据序列化）
memmap2 (memory-mapped dictionaries)\tmemmap2（内存映射词库）
jni (Android JNI bindings)\tjni（Android JNI 绑定）
snow / x25519-dalek (Noise protocol and key exchange)\tsnow / x25519-dalek（Noise 协议与密钥交换）
postcard / sha2 / hex / getrandom / socket2 (cross-device clipboard)\tpostcard / sha2 / hex / getrandom / socket2（跨设备剪贴板）
thiserror (error handling)\tthiserror（错误处理）
windows-rs (Windows TSF / IMM32 bindings)\twindows-rs（Windows TSF / IMM32 绑定）
sherpa-rs (Rust bindings for sherpa-onnx)\tsherpa-rs（sherpa-onnx 的 Rust 绑定）
proptest / hound (testing and audio reading, dev only)\tproptest / hound（测试与音频读取，开发期）
and all transitive dependencies and contributors in Cargo.lock\t以及 Cargo.lock 中的全部传递依赖及其贡献者
Dictionaries and data sources\t词库与数据来源
rime-ice (Ice Pinyin), rime-essay, rime-luna-pinyin, rime-pinyin-simp, rime-terra-pinyin, rime-stroke, rime-wubi, rime-cangjie\trime-ice（雾凇拼音）、rime-essay、rime-luna-pinyin、rime-pinyin-simp、rime-terra-pinyin、rime-stroke、rime-wubi、rime-cangjie
chinese-xinhua (idioms and xiehouyu)\tchinese-xinhua（成语与歇后语）
THUOCL (Tsinghua Open Chinese Lexicon)\tTHUOCL（清华大学开放中文词库）
Kangxi dictionary data (shunshi-kangxi-core, Shunshi.AI)\t康熙字典数据（shunshi-kangxi-core，Shunshi.AI）
OpenCC (Simplified/Traditional conversion), Unicode Unihan and the Unicode Character Database\tOpenCC（简繁转换）、Unicode Unihan 与 Unicode 字符数据库
Google Books Ngram Frequency (English association source)\tGoogle Books Ngram Frequency（英文联想词源）
Hundred Family Surnames (public domain) and project-curated tables\t百家姓（公有领域）与项目人工整理表
and contributors; see data/raw/LICENSES.md for sources and licenses\t及相关贡献者；逐条来源与许可见 data/raw/LICENSES.md
Platforms and frameworks\t平台与框架
Android: Kotlin, Jetpack Compose, AndroidX\tAndroid：Kotlin、Jetpack Compose、AndroidX
`;
