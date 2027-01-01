// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

// 设置/关于页翻译表（从 I18n.ets 拆出守 500 行门禁；同步 shared/i18n/en-zh.tsv）。
export const I18N_TABLE_E: string = `
Received files are saved here (each transfer gets a subfolder named after the first 8 chars of its ID); empty = ~/Downloads/opi.\t接收的文件先落到这里（每次传输再套一层 ID 前 8 位）；留空 = ~/Downloads/opi。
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
Space\t空格
Enter\t换行
Return\t回车
Sym\t符
CN\t中
EN\t英
Trad\t繁
Simp\t简
Pin\t拼
Reset\t重输
Rare\t生僻字
Split\t分词
Custom\t自定义
Lang\t中英
Numbers\t数字
Letters\t字母
Pinyin\t拼音
Switch to Traditional Chinese\t切到繁体
Switch to English\t切到英文
Toggle Chinese/English\t中英切换
Numbers & symbols\t数字与符号
Backspace\t退格
Shift\t大写
Switch to pinyin keyboard\t切换到拼音键盘
Next letter uppercase\t仅下一个字母大写
Caps lock\t大写锁定
Switch Simplified/Traditional\t简繁切换
Space — hold to record voice input\t空格，长按语音输入
Rare character keyboard\t生僻字键盘
Comma\t逗号
Period\t句号
Enumeration comma\t顿号
Question mark\t问号
Exclamation mark\t感叹号
Colon\t冒号
Semicolon\t分号
Left parenthesis\t左括号
Right parenthesis\t右括号
Left square bracket\t左方括号
Right square bracket\t右方括号
Left book-title mark\t左书名号
Right book-title mark\t右书名号
Double quote\t双引号
Single quote\t单引号
Tilde\t波浪号
Letters \t字母 
Number \t数字 
, letters \t，字母 
Number 0\t数字 0
, roots \t，字根 
Custom symbol, tap to choose\t自定义符号，点按选择
Custom symbol \t自定义符号 
, tap to insert, long press to change\t，点按输入，长按更换
Horizontal\t横
Vertical\t竖
Left-falling\t撇
Right-falling\t捺
Turning\t折
 (\t（
 key)\t 键）
Remove user word\t删除自造词
No candidates\t无候选
candidates\t个候选
Roots\t字根
Code\t编码
Search (pinyin/English)\t搜索（拼音/英文）
Search\t搜索
Back to emoji\t返回表情
Close emoji panel\t关闭表情页
No emoji available in this category\t该分类暂无可用表情
No kaomoji data\t没有颜文字数据
No kaomoji in this category\t该分类暂无颜文字
Category \t分类 
Own\t自有
Happy\t开心
Sad\t难过
Angry\t生气
Surprised\t惊讶
Shy\t害羞
Smileys\t笑脸
People\t人物
Animals\t动物
Plants\t植物
Food\t食物
Travel\t旅行
Activities\t活动
Objects\t物品
Tap a symbol to insert; swipe left or right to flip pages\t点符号上屏；左右滑动翻页
Close symbols page\t关闭符号页
Symbol category \t符号类目 
Internet\t网络
Marks\t角标
Numbering\t序号
Phonetic\t音标
Hiragana\t平假
Katakana\t片假
Arrows\t箭头
Special\t特殊
Bopomofo\t注音
Vertical forms\t竖标
Radicals\t部首
Cyrillic\t俄文
Greek\t希文
Latin\t拉丁
Box drawing\t制表
Taiwanese phonetic\t土音
Tibetan\t藏文
No Opi sticker data\t没有小欧表情数据
, insert image sticker\t，插入图片表情
Choose custom symbol\t选择自定义符号
No symbols available\t暂无可用符号
Rare characters · Choose radical\t生僻字 · 选部首
Rare characters · \t生僻字 · 
 (radical \t（部首 
) · Choose stroke count\t）· 选笔画数
Rare characters · Radical \t生僻字 · 部首 
 · \t · 
strokes\t画
‹ Back\t‹ 返回
Hide\t收起
No index data for this radical\t该部首没有索引数据
Rare character %s\t生僻字 %s
Radical %s\t部首 %s
All\t全部
Pure Wubi\t纯五笔
Clear input\t清空
Commit original text\t上屏原文
Ziranma\t自然码
Zhineng ABC\t智能ABC
Pinyin Jiajia\t拼音加加
Microphone permission is required for voice input\t需要麦克风权限才能语音输入
The speech engine is not supported on this device ABI\t当前设备 ABI 不支持语音引擎
Preparing on-device speech model…\t正在准备本地语音模型…
Speech engine downloaded but failed to load: %s\t语音引擎已下载但加载失败：%s
Speech engine not downloaded (model is ready). Open Settings → Speech to download the engine, then retry.\t语音引擎未下载（语音模型已就绪）。打开「设置 → 语音」下载语音引擎后重试。
Speech engine not downloaded yet. Open Settings → Speech to download the engine and model, then retry.\t语音引擎尚未下载。打开「设置 → 语音」下载语音引擎与模型后重试。
Failed to initialize speech model\t语音模型初始化失败
Model failed to load (%s)\t模型加载失败（%s）
Microphone read failed (%s)\t麦克风读取失败（%s）
Audio processing cannot keep up; shorten the recording\t音频处理跟不上，请缩短录音
Recognition timed out; please retry\t识别超时，请重试
No speech detected; please retry\t没有识别到语音，请重试
Event read failed (%s)\t事件读取失败（%s）
Failed to parse event\t事件解析失败
Microphone unavailable\t麦克风不可用
Failed to initialize microphone\t麦克风初始化失败
Speech recognition failed (%s)\t语音识别失败（%s）
Component list is missing %s\t组件清单缺少 %s
Cannot get speech engine manifest: %s\t无法获取语音引擎清单：%s
File size mismatch: server %s, expected %s\t文件大小不符：服务器 %s，应 %s
File too large\t文件超长
File size mismatch: downloaded %s, expected %s\t文件大小不符：下载 %s，应 %s
Speech engine file is empty: %s\t语音引擎文件为空：%s
Speech engine package is incomplete; missing %s\t语音引擎包不完整：缺 %s
Download failed (tried %s mirrors): %s\t下载失败（已尝试 %s 个源）：%s
SenseVoice (Chinese/English, recommended)\tSenseVoice（中英文，推荐）
Whisper small.en (high-accuracy English)\tWhisper small.en（英文高精度）
Preparing on-device model…\t正在准备本地模型…
Listening\t正在聆听
Transcribing…\t正在识别…
Speech model not downloaded\t语音模型未下载
Voice input not ready\t语音输入未就绪
Microphone permission needed\t需要麦克风权限
Voice input failed\t语音输入失败
First use loads about 230 MB of on-device model\t首次使用需加载约 230 MB 本地模型
Commits a segment every 3 seconds; tap “Stop” to finish, Cancel discards\t每 3 秒自动上屏一段；点“停止”结束，取消不会上屏
On-device offline recognition, please wait\t本地离线识别，请稍候
Download in Settings (recommended on Wi-Fi, private folder, SHA-256 verified)\t前往设置下载（建议 Wi-Fi，私有目录，校验 SHA-256）
Please retry\t请重试
Microphone permission granted; long-press Space again\t麦克风权限已授予，请再次长按空格
Microphone permission not granted; voice input unavailable\t未授予麦克风权限，无法语音输入
Grant permission\t去授权
Got it\t知道了
Download now\t去下载
Invalid file name (%s)\t文件名不能用（%s）
Cannot create dictionary folder\t建不了词库目录
Cannot move old dictionary file (%s)\t旧词库文件挪不动（%s）
Dictionary file exceeds limit (%s MiB)\t词库文件达到上限（%s MiB）
Cannot read selected file (%s)\t无法读取所选文件（%s）
Cannot read copied dictionary (%s)\t无法读取已拷贝的词库（%s）
Dictionary entries exceed limit (%s)\t词库条目达到上限（%s 条）
Too many imported dictionaries enabled (%s)\t同时启用的导入词库达到上限（%s 个）
Imported dictionary entries exceed limit (%s)\t导入词库总条目达到上限（%s 条）
Engine unavailable (%s)\t引擎不可用（%s）
Not a valid dictionary TSV (rejected by engine; limit may be reached)\t不是有效的词库 tsv（引擎拒收；也可能达到上限）
Selected file\t所选文件
Cannot read %s (%s)\t无法读取%s（%s）
Not a valid user-word JSON\t不是有效的用户词表 JSON
Reason unknown\t原因未知
Clipboard core call failed\t剪贴板内核调用失败
Saved to: %s\t已保存到：%s
Folder does not exist (it may have been cleaned up): %s\t目录不存在（可能已被系统清理）：%s
Opi sticker unavailable\t小欧表情暂不可用
Current app does not support images; text label inserted\t当前应用不支持插入图片，已用文字标签
Sticker image copied; long-press the text field and choose Paste\t表情图片已复制，请在输入框长按选择「粘贴」
opi · Emoji\t小欧·表情
Failed to read symbol_categories.tsv; symbols page will be empty: %s\tsymbol_categories.tsv 读取失败，符号页将为空: %s
Failed to read kaomoji.tsv; kaomoji page will be empty: %s\tkaomoji.tsv 读取失败，颜文字页将为空: %s
Action\t动作
Wu\t五
: \t：
Virtual keyboard \t虚拟键盘 
opi Status Bar\t小欧输入法 状态栏
opi Virtual Keyboard\t小欧输入法 虚拟键盘
opi Voice Input\t小欧输入法 语音输入
No speech engine component available on this platform\t当前平台没有可用的语音引擎组件
Loading model…\t正在加载模型…
Failed to create recognizer: %s\t创建识别器失败：%s
Old/unknown\t旧版/未知
The IME component in the target app is v%s; speech requires v%s. Sign out or restart Windows, or fully exit and reopen the app you are typing in, then retry.\t目标程序里的输入法组件是 v%s，语音需要 v%s。请注销或重启 Windows，或把正在输入的程序完全退出再打开后重试。
Opening microphone…\t正在打开麦克风…
Failed to finish recording: %s\t结束录音失败：%s
Recognition timed out (60 s): shorten the recording or check the model\t识别超时（60 秒）：请缩短录音或检查模型
Event buffer too small (%s B): recognizer and desktop binding versions do not match\t事件缓冲不足（%s B）：识别器与桌面绑定版本不一致
Failed to read recognition event (%s): %s\t读取识别事件失败（%s）：%s
Commit channel error: %s\t上屏通道异常：%s
Commit failed: %s\t上屏失败：%s
Recognizer internal error\t识别器内部错误
(no speech detected)\t（未识别到语音）
Commit failed: %s (will retry once when the overlay closes)\t上屏失败：%s（关闭浮层时会再试一次）
Failed to write audio (%s): %s\t音频写入失败（%s）：%s
Model failed to load: %s\t模型加载失败：%s
Speech input is off: open Settings → Speech to enable it\t语音输入已关闭：打开 设置 → 语音 打开总开关
Failed to start recognition: %s\t启动识别失败：%s
Speech engine not downloaded (about %s MB): open Settings → Speech to download the engine first, then the model\t语音引擎未下载（约 %s MB）：打开 设置 → 语音 先下载语音引擎，再下载模型
Model %s not downloaded (about %s MB): open Settings → Speech to download\t未下载 %s 模型（约 %s MB）：打开 设置 → 语音 下载
Preparing bundled model… %s%\t正在准备内置模型… %s%
Internal speech error: %s\t语音内部错误：%s
Whisper high-accuracy English\tWhisper 英文高精度
SenseVoice on-device recognition\tSenseVoice 本地识别
Loading model… first load may take tens of seconds (reused afterwards)\t正在加载模型…首次加载可能需要几十秒（之后复用）
(elapsed %s s)\t（已 %s 秒）
Recording… %s segments committed; auto-commits every 3 s, tap “Stop” to finish\t正在录音…已上屏 %s 段；每 3 秒自动上屏一段，点「停止」结束
Inserted at cursor; you can close\t已输出到光标，可关闭
Recognition finished\t识别结束
Open settings\t打开设置
Microphone unavailable: no input device can record (16/44.1/48 kHz, 16-bit required)\t麦克风不可用：系统没有可录音的输入设备（需要 16/44.1/48 kHz、16 bit）
Microphone unavailable (possibly in use by another app): %s\t麦克风不可用（可能被其他程序占用）：%s
Failed to read recording: %s\t录音读取失败：%s
Cannot create data folder: %s\t无法创建数据目录：%s
Remote content received, but writing to the local clipboard failed\t收到远端内容，但写入本机剪贴板失败
Clipboard adapter unavailable (not supported by this desktop environment)\t剪贴板适配器不可用（当前桌面环境不支持）
Control request is not a JSON object\t请求不是 JSON 对象
Missing action\t缺 action
Unknown action: %s\t未知动作：%s
Missing query\t缺 query
Search query is empty or too long\t搜索词为空或过长
Missing text\t缺 text
Text is empty or too long\t文本为空或过长
Unknown control operation: %s\t未知控制操作：%s
Cannot reach the input method (candidate window not running, or TSF not connected)\t连不上输入法（候选窗进程未运行，或 TSF 未连接）
Cannot reach the input method (candidate window not running)\t连不上输入法（候选窗进程未运行）
The input method rejected the action\t输入法拒绝了该动作
The input method rejected the request\t输入法拒绝了该请求
The input method rejected the search request\t输入法拒绝了搜索请求
Search response is missing texts\t搜索应答缺 texts
`;
