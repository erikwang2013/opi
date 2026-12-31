// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

// 设置/关于页翻译表（从 I18n.ets 拆出守 500 行门禁；同步 shared/i18n/en-zh.tsv）。
export const I18N_TABLE_E: string = `Received files are saved here (each transfer gets a subfolder named after the first 8 chars of its ID); empty = ~/Downloads/opi.\t接收的文件先落到这里（每次传输再套一层 ID 前 8 位）；留空 = ~/Downloads/opi。
“Choose folder…” is equivalent to entering an absolute path.\t「选择目录…」与手填绝对路径等价。
Receive by default (transfers from paired devices are saved directly to the receive folder)\t默认接收（已配对设备发来的传输直接保存到接收目录）
Enable cross-device transfer (off by default)\t启用跨设备传输（默认关）
No devices found yet. Make sure both devices are on the same LAN and have transfer enabled; \t还没有发现设备。确认两台设备在同一局域网、都已开启传输开关；
Choose files…\t选择文件…
Choose folder…\t选择文件夹…
Choose media…\t选择媒体…
Send text…\t发送文本…
Send clipboard\t发送剪贴板
Text and clipboard go to all trusted devices by default; check “selected device only” to exchange only with the selected device.\t文本与剪贴板默认发给所有已信任设备；勾选「只和选中设备收发」后只与选中设备互通。
Files/folders use the transfer channel and go only to the device selected above.\t文件/文件夹使用传输通道，只发给上面选中的设备。
Active and recent transfers\t进行中与最近传输
No transfers yet. Incoming requests appear here first and are saved only after confirmation.\t还没有传输。入站请求会先显示在这里，确认后才落盘。
Notes\t说明
· Communicate only with paired/trusted devices; the trust table lives in the core and is shared with the clipboard page.\t· 只与已配对/已信任设备通信；信任表在内核里，与剪贴板页共用。
· At most 128 entries per transfer (including folders), 2 GiB per file, 8 GiB total; validated up front after selection.\t· 单次最多 128 个条目（含文件夹）、单文件 2 GiB、总计 8 GiB；选完即前置校验。
· Received transfers are saved under “Receive folder”/<first 8 chars of transfer ID> (default ~/Downloads/opi); click “Open” when done.\t· 接收的传输保存到「接收目录」/<传输 ID 前 8 位>（默认 ~/Downloads/opi），完成后可点「打开」。
· Keep the settings process running during transfers; cancel also notifies the peer.\t· 传输中请保持设置窗所在进程运行；取消会同时通知对端。
Device name changed; transfer restarted\t设备名已更改，传输已重启
Transfer service stopped\t传输服务已停止
Waiting\t等待中
Transferring\t传输中
Enter an absolute path, e.g. ~/Downloads/Receive\t请填绝对路径，例如 ~/Downloads/接收
Target device does not exist\t目标设备不存在
Can only send to paired/trusted devices\t只能发送给已配对/已信任设备
Target device is offline\t目标设备不在线
Transfer service is not running; turn on transfer first\t传输服务未启动，请先打开传输开关
Cannot build file list\t无法生成文件清单
No paired/trusted devices\t没有已配对/已信任设备
No plain text in the local clipboard\t本机剪贴板没有纯文本
Waiting for confirmation\t待确认接收
Cannot create receive folder: \t无法创建接收目录：
Transfer response failed (may have timed out)\t传输应答失败（可能已超时）
Cancel failed (may already be finished)\t取消失败（可能已结束）
Transfer failed\t传输失败
Waiting for the other device to accept\t等待对方接收
opi: the engine did not remove dictionary %@ (file deleted; it will not load after restart)\topi: 引擎里没删掉词库 %@（文件已删，重启后不再装载）
Restart the app to apply\t重启 App 后生效
Restart the app to apply / Restart the app to apply\t重启 App 后生效 / Restart the app to apply
Sync plain-text clipboard over the same LAN: LAN discovery + encrypted sessions. Off by default; both ends must show the same 6-digit confirmation code when pairing. Remote content is written only to the clipboard and never pasted automatically.\t同一局域网内同步纯文本剪贴板：局域网发现 + 加密会话。默认关闭；配对时两端必须显示同一个 6 位确认码。远端内容只写入剪贴板，不自动粘贴。
Send and receive files, folders, media, text, and plain-text clipboard over the same LAN. Sent only to paired/trusted online devices; pairing codes must match on both ends. Off by default.\t同一局域网内收发文件、文件夹、媒体、文本和纯文本剪贴板。只发给已配对/已信任且在线设备；配对码要两端一致。默认关闭。
Received files are saved here (each transfer gets a subfolder named after the first 8 chars of its ID); empty = ~/Downloads/opi. “Choose folder…” is equivalent to entering an absolute path.\t接收的文件先落到这里（每次传输再套一层 ID 前 8 位）；留空 = ~/Downloads/opi。「选择目录…」与手填绝对路径等价。
No devices found yet. Make sure both devices are on the same LAN and have transfer enabled; macOS 15+ requests Local Network permission on first listen.\t还没有发现设备。确认两台设备在同一局域网、都已开启传输开关；macOS 15+ 首次监听时会请求本地网络权限。
Text and clipboard go to all trusted devices by default; check “selected device only” to exchange only with the selected device. Files/folders use the transfer channel and go only to the device selected above.\t文本与剪贴板默认发给所有已信任设备；勾选「只和选中设备收发」后只与选中设备互通。文件/文件夹使用传输通道，只发给上面选中的设备。
Opi Input Method\t小欧输入法
System Settings\t系统设置
Tap Open Voice Input and speak; the result is inserted back into the keyboard.\t点「打开语音输入」说话，识别结果会回填到键盘。
Uses iOS on-device speech recognition with no model download; audio is processed in memory only.\t使用 iOS 系统本地语音识别，无需下载模型；音频只在内存中处理。
Open Voice Input\t打开语音输入
Discover paired devices on the same LAN and send files, folders, media, text, and plain-text clipboard.\t在同一局域网发现已配对设备，收发文件、文件夹、媒体、文本与纯文本剪贴板。
Transfers stay entirely on the LAN and go only to paired/trusted devices.\t传输完全在局域网内进行；只发给已配对/已信任设备。
Keyboard extensions cannot transfer in the background: enable the transfer entry in keyboard settings first, then tap the toolbar icon to come here.\t键盘扩展不能后台传输：先在键盘设置里打开传输入口开关，点工具条图标会跳到这里。
Open Cross-device Transfer\t打开跨设备传输
Enable the keyboard (3 steps)\t启用键盘（三步）
1. Open Settings → General → Keyboard → Keyboards → Add New Keyboard and choose “Opi Input Method”.\t1. 打开「设置 → 通用 → 键盘 → 键盘 → 添加新键盘」，选择「小欧输入法」。
2. Long-press the globe key in any text field and switch to “Opi Input Method”.\t2. 在任意输入框里长按地球键，切换到「小欧输入法」。
3. On first use, allow the keyboard when the system prompts you.\t3. 第一次使用时，如系统提示，请在键盘上允许本键盘。
Open System Settings\t打开系统设置
iOS does not let apps jump directly to the Keyboard settings page: the button opens the Settings home, then follow step 1 manually.\tiOS 不让 App 直接跳到「键盘」设置页：按钮只到系统设置首页，再按第 1 步手动进入。
Where are the settings\t设置在哪里
Open the Opi keyboard and tap the gear on the top toolbar (⚙, left of the hide key).\t调出小欧键盘，点顶部工具条上的齿轮（⚙，在收起键左边）。
Common: learning, fuzzy pinyin (per pair), typo correction, abbreviated pinyin.\t常用：学习、模糊音（逐组）、拼音纠错、简拼。
Keys: Chinese punctuation, Shuangpin layout, keyboard modes (one-handed / dark / elder).\t按键：中文标点、双拼布局、键盘模式（单手 / 暗光 / 长辈）。
Appearance: 12 skins. Symbols & emoji: the “Own” sticker switch on the emoji page.\t外观：12 款皮肤。符号与表情：表情页「自有」贴纸开关。
Cross-device: the “show transfer entry in toolbar” switch in the clipboard section (off by default); tapping the icon opens this app.\t跨设备：剪贴板节里的「工具条显示传输入口」开关（默认关），点图标跳到本 App。
About: version, homepage, project, blog, and privacy policy links.\t关于：版本、主页、项目、博客与隐私政策地址。
The host app and keyboard extension do not share a container by default; settings do not sync between them. The settings that actually apply live only in the keyboard, so no fake switches are shown here.\t宿主 App 与键盘扩展默认没有共享容器，两边设置不会互相同步。真正生效的设置只在键盘内，所以这里不摆会撒谎的开关。
Data & privacy\t数据与隐私
Typing, candidates, and word learning all stay on-device.\t输入、候选与用户词学习全部在本机完成。
Speech recognition uses iOS on-device capabilities; audio is handed to the system in memory only, never written to disk, uploaded, or used to download any speech model.\t语音识别使用 iOS 系统本地能力；音频只在内存中交给系统识别，不落盘、不上传，也不下载任何语音模型。
Learned words live only in the keyboard extension's own container and are deleted with the app; no server is involved.\t学到的词只存在键盘扩展自己的容器里；删除 App 即一并删除，不经过任何服务器。
Voice results return through a tagged clipboard by default; the keyboard needs Full Access to read it unless a signed build enables App Group.\t语音结果默认经带标记的剪贴板回填；键盘需「允许完全访问」才能读取，签名构建若启用 App Group 则不需要。
The keyboard does not need Full Access to type; password fields are forced by the system to use the built-in keyboard.\t键盘不需要「允许完全访问」即可打字；密码输入框由系统强制使用内置键盘。
Opi Input Method (opi) v\t小欧输入法（opi）v
 · Back to basics, a multi-platform input method for everyone.\t · 回归本质、人人可用的多端输入法。
Code is MIT licensed; dictionary data is licensed separately from the code. © 2026 erik.xyz\t代码按 MIT 许可；词库数据与代码分开授权。© 2026 erik.xyz
Open People Input · open, pure, cross-platform\tOpen People Input · 开放、纯粹、跨端
Back to basics: an offline input method for everyone\t回归本质、人人可用的离线输入法
Stopped\t未启动
This device: \t本机：
Enable cross-device transfer\t启用跨设备传输
Turning it off stops discovery and transfer; when the app goes to the background the system suspends it and transfers may be interrupted.\t关闭后停止发现与传输；App 退到后台会被系统挂起，传输可能中断。
Nearby devices see this name; Chinese, English letters, digits, - － _ ＿; renaming restarts transfer automatically.\t附近设备会看到这个名字；中文、英文字母、数字、- － _ ＿，改名后自动重启传输。
No devices found yet. Make sure both devices are on the same LAN, are paired, and Local Network access is allowed.\t还没有发现设备。确认两台设备在同一局域网、都已配对，并允许本地网络访问。
Send to: \t发送给：
Choose device\t选择设备
Files…\t文件…
Folder…\t文件夹…
Media…\t媒体…
Check that both devices show the same 6-digit code before trusting.\t核对两台设备显示相同的 6 位数字，再决定是否信任。
No transfers yet. Incoming requests are shown here first and saved only after confirmation.\t还没有传输。对方发来请求时会先弹窗，确认后才落盘。
Communicate only with paired/trusted devices; without an App Group this page and the keyboard extension have separate trust tables.\t只与已配对/已信任设备通信；未配置 App Group 时，本页与键盘扩展的信任表各自独立。
At most 128 entries per transfer (including folders), 2 GiB per file, 8 GiB total; validated up front after selection.\t单次最多 128 个条目（含文件夹）、单文件 2 GiB、总计 8 GiB；选完即前置校验。
Text and clipboard go to all trusted devices by default; turning on “selected device only” exchanges only with the selected device and never pastes automatically.\t文本与剪贴板默认发给所有已信任设备；开启「只和选中设备收发」后只与选中设备互通，不会自动粘贴。
Received files are saved to the app's Documents/opi/<first 8 chars of transfer ID>; view them in Files → On My iPhone → Opi Input Method, then share to open when done.\t接收保存到 App 的 Documents/opi/<传输 ID 前 8 位>；可在「文件」App 的「我的 iPhone/小欧输入法」查看，完成后用系统分享打开。
iOS suspends the app when it goes to the background: keep this page in the foreground or transfers may be interrupted.\tiOS 会在 App 退到后台后挂起：请保持本页在前台，否则传输可能中断。
Sends through trusted devices' clipboard channel (up to 256 KiB); never pastes automatically. For long text, copy first and send the clipboard instead.\t经已信任设备的剪贴板通道发送（最多 256 KiB），不会自动粘贴。长文本请先复制再发送剪贴板。
Enter text\t输入文本
 items · \t 个条目 · 
Saved to the app's Documents/opi after accepting.\t接收后保存到 App 的 Documents/opi。
Incoming transfer request\t收到传输请求
Transfer service is not running; try again shortly\t传输服务未启动，请稍候重试
Transfer core error\t传输内核报错
Transfers cannot run in the background in a keyboard extension: turning on the switch above only adds a toolbar entry; tapping it opens the host app's transfer page, where discovery and transfer run.\t传输不能在键盘扩展里后台运行：打开上面的开关只会让工具条多一个入口，点它跳到宿主 App 的传输页，发现/收发都在宿主 App 完成。
Tap the microphone button in the keyboard toolbar to open the Opi app voice page; recognition uses iOS on-device capabilities and audio is processed in memory only, never written to disk or uploaded. Results are inserted automatically when returning to the keyboard; clipboard fallback requires Full Access (except App Group builds).\t点键盘工具条的麦克风按钮会打开小欧 App 语音页；识别使用 iOS 系统本地能力，音频只在内存中处理，不落盘、不上传。结果回到键盘时自动插入；剪贴板回填需「允许完全访问」（App Group 构建除外）。
The keyboard extension may not be allowed to open links; copy and paste into a browser instead.\t键盘扩展不一定会被允许打开链接，复制后可粘贴到浏览器。
The host app and keyboard extension do not share a container by default; settings do not sync between them. The actual settings that apply live only in the keyboard, so no fake switches are shown here.\t宿主 App 与键盘扩展默认没有共享容器，两边设置不会互相同步。真正生效的设置只在键盘内，所以这里不摆会撒谎的开关。
Tapping a link copies the address to the clipboard first, then tries to open the browser; the keyboard extension may not be allowed to open links, so you can paste into a browser.\tTapping a link copies the address to the clipboard first, then tries to open the browser;键盘扩展不一定会被允许打开链接，复制后可粘贴到浏览器。
Built-in fallback dictionary (full dictionary not installed)\t内置回退词库（完整词库未装上）
Full dictionary\t完整词库
Pairing requested\t对方请求配对
Confirm pairing\t确认配对
Selecting the target folder failed\t选择或复制文件失败
Input method not ready; reopen the keyboard\t输入法尚未就绪，请重新打开键盘
Device connection lost; select a device to send again\t设备连接已断开，请重新选择发送
No paired devices; complete numeric pairing in Settings first\t没有已配对设备；请先在设置里完成数字配对
Text send failed\t文本发送失败
Same content as last send; suppressed by loop prevention\t与上次发送内容相同，已由防回环规则抑制
Input method not ready\t输入法尚未就绪
Cancel transfer failed\t取消传输失败
Failed to open receive folder\t打开接收目录调用失败
Keyboard session ended\t键盘会话已结束
Connection closed\t连接已断开
Cross-device clipboard is not running\t跨设备剪贴板未运行
Clipboard read permission not granted\t系统未授予剪贴板读取权限
No plain text in the system clipboard\t系统剪贴板里没有纯文本
Clipboard content exceeds 256 KiB; not synced\t剪贴板内容超过 256 KiB，未同步
Clipboard text sent (paired devices only)\t已发送剪贴板文本（仅已配对设备）
Clipboard read permission not granted\t未获得剪贴板读取授权
Failed to write to the system clipboard\t写入系统剪贴板失败
Failed to send to a paired device\t发送到一台已配对设备失败
Clipboard engine error\t跨设备剪贴板调用失败
Clipboard core error\t剪贴板内核错误
Incomplete manifest write\t清单写入不完整
Failed to read built-in model\t读取内置模型失败
Failed to write built-in model\t写入内置模型失败
Built-in model size mismatch\t内置模型大小不符
Failed to write model (storage full?)\t模型写入失败（存储空间不足？）
No matching word model\t不记词
Letters commit directly\t字母直接上屏
Expand candidates\t展开候选
No items selected\t没有选择任何项目
Setting sun\t落日
`;
