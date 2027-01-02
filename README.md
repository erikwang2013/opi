**[English](README.en.md) · [中文](README.md)**

# Open People Input (OPI)

中文名**小欧**（也是项目宠物名），英文名 **opi**。一款回归本质、人人可用的多端输入法。

> **官网**：[opi.erik.xyz](https://opi.erik.xyz) · **下载**：[GitHub Releases](https://github.com/erikwang2013/opi/releases) · **安装文档**：[docs/install/](docs/install/README.md)

[![OPI 官网首页](docs/site-preview.png)](https://opi.erik.xyz)

## 下载与安装

| 平台 | 产物 | 安装 |
|---|---|---|
| Android | APK（完整 / 普通 / 基础） | 见 [Android 安装](docs/install/android.md) |
| Windows | EXE（完整 / 普通 / 基础，unsigned） | 见 [Windows 安装](docs/install/windows.md) |
| Linux | DEB / RPM（完整 / 普通 / 基础） | 见 [Linux 安装](docs/install/linux.md) |
| Linux（Nix / NixOS） | Nix 离线二进制缓存包 / Nix flake（fcitx5 插件 + 桌面应用） | 见 [Nix 安装](docs/install/nix.md) |
| macOS | PKG（内测，unsigned） | 见 [macOS](docs/install/macos.md) |
| iOS | IPA（内测，unsigned） | 见 [iOS](docs/install/ios.md) |
| HarmonyOS | HAP（内测，unsigned） | 见 [HarmonyOS](docs/install/harmony.md) |

安装包分三档：

- **完整包 / 普通包**：全部词库随包；Android / Windows / Linux 桌面端的语音引擎与模型按需下载（不再内置 615MB 模型，安装包低于 100MB；完整包保留为兼容档位，下载同一份轻量产物）；macOS 与鸿蒙安装包内置语音引擎（模型仍按需下载），iOS 使用系统本地语音。
- **基础包**：app 代码 + 拼音主词库；Android / Windows / Linux 桌面端的语音引擎、模型与扩展词库在设置页按需下载。

Linux 装完必须把 OPI 加进 fcitx5 输入法组，见 [Linux 安装 §4](docs/install/linux.md)。NixOS 可用 `programs.opi.enable = true` 模块接入 fcitx5，见 [Nix 安装](docs/install/nix.md)。

## 核心

- **一份引擎，六端原生客户端**：Android、Windows、Linux、iOS、macOS、鸿蒙。
- **本地优先**：输入、剪贴板与语音识别默认只在本机；无账号、无广告、无遥测。
- **可核对的隐私**：依赖表与代码开源；关于页提供应用内隐私政策（Android 与桌面内置离线页面）。
- **内置词库**：拼音、繁体、五笔、笔画、生僻字、高频词与联想，覆盖全国省市区乡镇村五级地名、自然地理、景区名胜与历史古称别称，成语、歇后语、谚语俗语、网络流行语、河南话与康熙字组词，以及神话传说、常用人名、影视、古今人物、娱乐、体育赛事与游戏等常用专名；简体词组同步生成对应繁体，另补繁体专形成语；主词库采用源词库 + 组合编码的 v2 紧凑格式、笔画/五笔码表采用去偏移的 v3 紧凑格式（中英文词表同样压缩），离线可用。
- **跨设备传输**：局域网发现与加密会话，文件/文件夹/照片/文本/剪贴板；新设备需两端核对 6 位确认码，已配对设备自动重连，文件传输限速上限 2 GiB/s，设置提供「默认接收」开关；多设备可指定收发对象。
- **智能联想**：提交词组后给出语义续接（默认关闭，可在设置开启）；联想小表按词边界与最长匹配过滤，避免跨词碎片和数字模板噪声，候选附链式续接。
- **五笔**：26 键键面显示每键字根（最多 4 个），长按字母键可选择该键全部字根并进入编码组合匹配（不直接上屏；输入预览按所选字根组合显示，Android / iOS / 鸿蒙）。
- **本地语音**：SenseVoice / Whisper 本机识别，音频不落盘、不上传；Android / Windows / Linux 桌面端语音引擎与模型均不内置、首次安装/升级后提示按需下载；macOS / 鸿蒙安装包内置引擎、模型按需下载；iOS 使用系统本地语音识别。
- **本地数据**：Windows 用户私有目录 `%LOCALAPPDATA%\opi` 保存设置、自定义短语与学习词频（系统按用户隔离 ACL，跨升级保留，卸载时可选择保留；旧版 `<install>\data` 下的数据首次读取自动沿用）；语音引擎与模型保存在 `%LOCALAPPDATA%\opi\models`，升级同样保留。
- **小欧宠物与十二形态**：输入状态驱动小欧表情；移动端顶部还有笑、欢乐、哭、沮丧、惊恐、愤怒、撒娇、卖萌、讨好、敲打、捂脸、吐舌头十二形态轮播。
- **可验证的性能**：引擎热路径、首帧与候选取回均有测试与预算，见 [性能记录](docs/performance.md)。

## 验证边界

各端验证到哪一层、哪些仍未上机，统一以 [docs/install/README.md](docs/install/README.md) 对应章节为准。iOS / macOS / 鸿蒙目前是可构建的内测产物，签名与真机运行仍需自行验证。

## 开发

```bash
cargo test --locked -p engine-core -p engine-data -p opi-clip
./desktop/gradlew -p desktop test
./android/gradlew -p android testDebugUnitTest
```

构建、打包与各端工具链见 [docs/install/](docs/install/README.md)；站点真源在 [`site/`](site/index.html)。

## 许可证

- **代码**：MIT，见 [`LICENSE`](LICENSE)。
- **词库数据**：与代码分开授权，逐条来源与许可见 [`data/raw/LICENSES.md`](data/raw/LICENSES.md)。
- **视觉资产**：小欧形象、贴纸、图标与文档展示图为项目专有资产，商业使用需书面授权，见 [`ASSETS-LICENSE.md`](ASSETS-LICENSE.md)。

<!-- assets-license:start -->
## 视觉资产授权 / Visual Assets License

小欧形象、自有表情、贴纸映射表、应用图标与文档展示图是**专有资产，不是开源内容**：商业使用需取得书面授权；个人非商业用途可随未修改的官方发行版原样使用。代码仍为 MIT；OpenMoji（CC BY-SA 4.0）与颜文字（MIT）按各自上游许可。详见 [ASSETS-LICENSE.md](ASSETS-LICENSE.md)。
<!-- assets-license:end -->
