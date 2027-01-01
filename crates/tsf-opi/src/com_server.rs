// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! COM 服务器面（Windows 目标专属）：类工厂 + 四个 `Dll*` 导出 + 注册/注销。
//!
//! 【本机（Linux）无法验证的部分，别当成已验】DLL 链接需要 MSVC/SDK 导入库
//! （本机全盘零命中），注册效果需要 Windows + regsvr32 + 一个收字的宿主
//! （Word/记事本）。本机天花板是 `cargo check --target x86_64-pc-windows-msvc`：
//! 它证明**这些 API 名与签名与 windows crate 0.62 相符**（fcitx5 轨那 7 处 API
//! 误写就是没人编译过才长期存活），不证明注册能成、更不证明能打字。
//!
//! 【注册写什么】见 `registration.rs` 的 `register()`：COM 那一段手写注册表
//! （全模块唯一手写的部分），TSF 那一段调官方 API 让 TSF 自己写。CLSID/GUID
//! 字面量与键路径拼法都在 `dll.rs`，并有主机单测钉住（`dll_tests.rs`）。

use core::ffi::c_void;
use std::panic::{AssertUnwindSafe, catch_unwind};
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex};

use windows::Win32::Foundation::{
    CLASS_E_CLASSNOTAVAILABLE, CLASS_E_NOAGGREGATION, E_FAIL, E_POINTER, HMODULE, S_FALSE, S_OK,
};
use windows::Win32::System::Com::{IClassFactory, IClassFactory_Impl};
use windows::Win32::System::LibraryLoader::{
    GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS, GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
    GetModuleFileNameW, GetModuleHandleExW,
};
use windows::core::{BOOL, GUID, HRESULT, IUnknown, Interface, PCWSTR, Ref, Result, implement};

use crate::candidate_io::CandidateAction;
use crate::candidate_sink::CandidateSink;
use crate::dict_path;
use crate::dll::{CLSID_TEXT_SERVICE, DllLock, dll_can_unload};
use crate::registration::{register, unregister};
use crate::settings;
use crate::state::{EngineShared, SharedAction, TsfSharedState};
use crate::tsf::{TsfSink, TsfTextService, ensure_panic_hook};

/// 每个 COM 出口（vtable 方法 + `Dll*` 导出）都要经过这里。
///
/// panic 逃出 `extern "system"` = abort 宿主进程 —— 我们是 in-proc，宿主就是
/// 用户的 Word/浏览器。与 `tsf.rs` / `fcitx5-opi` / `jni.rs` / `cabi.rs` 同一策略：
/// 兜住并转成 E_FAIL（调用方看到"失败"，而不是宿主消失）。
fn guard(f: impl FnOnce() -> Result<()>) -> Result<()> {
    ensure_panic_hook();
    catch_unwind(AssertUnwindSafe(f)).unwrap_or_else(|_| Err(E_FAIL.into()))
}

/// `Result` 形态的出口 → `HRESULT` 形态（`Dll*` 导出的返回类型）。
fn com_exit(f: impl FnOnce() -> Result<()>) -> HRESULT {
    guard(f).map_or_else(|e| e.code(), |()| S_OK)
}

/// 把 `dll.rs` 里的 GUID 字面量解析成 `GUID`。
///
/// 只有一个来源（那 36 字符的字面量）：注册表键名由它拼、`GUID` 由它解析，
/// 不存在"两处各写一遍 GUID 然后慢慢漂移"。形状由主机测试
/// `guid_literals_have_parseable_shape` 钉住 —— 解析失败只可能是有人改错了
/// 字面量（编译得过、单测会红），此处返回 E_FAIL 而不是猜一个。
pub(crate) fn parse_guid(s: &str) -> Result<GUID> {
    GUID::try_from(s).map_err(|_| E_FAIL.into())
}

// ---------- 类工厂 ----------

/// COM 的类工厂：`DllGetClassObject` 返回它，它再按需造服务对象。
#[implement(IClassFactory)]
struct ClassFactory {
    /// 工厂自己占一把模块锁：COM 拿得到工厂，就说明还要用它创建对象。
    /// 有了这一把，即使 `LockServer` 的记账与 COM 的账簿对不上，DLL 也不会在
    /// 工厂还活着时被卸载（`dll.rs` 讲的正是这个崩溃场景）。
    _self_lock: DllLock,
    /// `LockServer(true)` 的锁；`LockServer(false)` 归还。
    server_lock: Mutex<Option<DllLock>>,
}

impl ClassFactory {
    fn new() -> Self {
        Self {
            _self_lock: DllLock::new(),
            server_lock: Mutex::new(None),
        }
    }
}

impl IClassFactory_Impl for ClassFactory_Impl {
    /// `riid`/`ppvobject` 是 **COM 传来的裸指针**，windows-rs 不替我们判空，
    /// 所以这一层自己判；失败路径上 `*ppvobject` 必须先置 NULL —— 宿主会检查它。
    fn CreateInstance(
        &self,
        punkouter: Ref<IUnknown>,
        riid: *const GUID,
        ppvobject: *mut *mut c_void,
    ) -> Result<()> {
        guard(|| {
            // 聚合不支持：本服务不设计成被别的 COM 对象包在里面（TSF 传 NULL）。
            // 必须答 CLASS_E_NOAGGREGATION（不是 E_FAIL）：COM 规定的那一个码。
            if !punkouter.is_null() {
                return Err(CLASS_E_NOAGGREGATION.into());
            }
            if riid.is_null() || ppvobject.is_null() {
                return Err(E_POINTER.into());
            }
            // SAFETY: ppvobject 非空（上面判过）。
            unsafe { *ppvobject = core::ptr::null_mut() };

            // 词库解析：环境变量 → DLL 同目录 → %LOCALAPPDATA%\opi → 内置回退
            // （顺序与理由见 `dict_path` 模块头）。这里**只传候选原料**，判定逻辑
            // 全在 `dict_path`（平台中立、有主机单测）—— 本函数在 Linux 上跑不到。
            //
            // 为什么不再是「先给一个可能不存在的路径」：那条路（`TsfLogic::load`
            // 对坏路径返回 Err）会让**服务创建不出来**，用户看到"输入法整个不在"，
            // 比词库小更糟。现在解析层自己就带逐候选回退，`with_dict` 没有失败路径。
            let env = dict_path::env_dict_path();
            let dll_dir = dll_dir();
            let local_app_data = std::env::var_os("LOCALAPPDATA");
            // 2027-01-01：用户数据（短语/学习词频/引擎）优先安装目录 data（跨升级保留），
            // 否则回退旧的 %LOCALAPPDATA%\opi；进程内缓存一次。
            let user_identity =
                std::env::var_os("USERPROFILE").or_else(|| std::env::var_os("USERNAME"));
            dict_path::remember_data_root(
                local_app_data.as_deref(),
                dll_dir.as_deref(),
                user_identity.as_deref(),
            );
            let loaded = dict_path::load_dict(
                env.as_deref(),
                dll_dir.as_deref(),
                local_app_data.as_deref(),
            );
            // 繁体词库是可选增强：缺/坏 → None，引擎的 Traditional 模式回退主库。
            let trad = dict_path::load_trad(
                env.as_deref(),
                dll_dir.as_deref(),
                local_app_data.as_deref(),
            );
            // GUI 宿主没有 stderr：`tlog!` 同时写 stderr 与 `OutputDebugStringW`。
            // 日志的**格式**在 `DictLoad::log_line` 里，那部分有主机单测。
            tlog!("tsf-opi: {}", loaded.log_line());
            tlog!("tsf-opi: {}", trad.log_line());

            // B1 接线，三步，**顺序不能换**（互相引用的死结见 state.rs 模块头）：
            // 1) `engine` 先建（回调与服务对象共用**同一份**，前者只有这一半能用
            //    —— 读线程拿不到 `ITfContext`，理由见 state.rs 的线程模型）；
            // 2) 回调只依赖 engine；3) sink 依赖回调 —— 建好后回填进回调的一次性槽位。
            // sink 是 CandidateSink（C3 生产实现）：惰性连 named pipe，候选窗
            // 进程不在时降级为 no-op，不会让 CreateInstance 失败。
            let engine = Arc::new(EngineShared::with_dicts(loaded.dict, trad.dict));
            // 「属性设置」：创建时读一次（读不到 = 全默认）。之后 `Activate` 与控制面
            // `reload`（ctl.rs）再读；导入词库（`DisabledDicts` 名单 + 词库目录）
            // 就在同一次里装载，见 extra_dicts.rs。
            if let Some(mut logic) = engine.lock_logic() {
                let lap = std::env::var_os("LOCALAPPDATA");
                let dicts = dict_path::dicts_dir(lap.as_deref());
                logic.apply_settings(settings::load(lap.as_deref()), &dicts);
                // 中英两套自定义短语与设置同一次重读（宿主文件在 dicts 的父目录）。
                logic.apply_custom_phrases(crate::custom_phrases::load(&dicts));
                logic.apply_english_custom_phrases(crate::custom_phrases::load_english(&dicts));
            }
            let action = Arc::new(SharedAction::new(Arc::clone(&engine)));
            let sink: Arc<dyn TsfSink> = Arc::new(CandidateSink::new(
                Arc::clone(&action) as Arc<dyn CandidateAction>,
                Arc::clone(&engine),
            ));
            // 回填失败只可能是重复初始化（本处是唯一调用点）→ 记一行，不中断：
            // 服务照常可用，只是点选后窗口不会自动刷新。比起让输入法整个不存在，
            // 这个降级明显更轻。
            if !action.attach_sink(Arc::clone(&sink)) {
                tlog!("tsf-opi: 候选窗回调的 sink 槽位已有值，点选后窗口不会自动刷新");
            }
            let service = TsfTextService::new(TsfSharedState::new(engine), sink);
            let unknown: IUnknown = service.into();
            // SAFETY: riid 指向 COM 给的合法 GUID（非空已判），ppvobject 是可写
            // 位置；unknown 在本次调用期间存活，query 会为调用方 AddRef 一份。
            let hr = unsafe { unknown.query(riid, ppvobject) };
            hr.ok()
        })
    }

    fn LockServer(&self, flock: BOOL) -> Result<()> {
        guard(|| {
            let mut slot = match self.server_lock.lock() {
                Ok(g) => g,
                Err(_) => return Err(E_FAIL.into()), // 中毒锁：别经 COM vtable 泄漏 panic
            };
            // 幂等赋值而非计数：COM 说要配对调用，重复调用是它的错。就算记错了，
            // `_self_lock` 仍保证工厂活着时 DLL 不会被卸载。
            *slot = if flock.as_bool() {
                Some(DllLock::new())
            } else {
                None
            };
            Ok(())
        })
    }
}

// ---------- 四个导出 ----------

/// `DllGetClassObject`：COM 按注册表里的 CLSID 找到本 DLL 后调它取类工厂。
///
/// `#[unsafe(no_mangle)]` + `extern "system"` 缺一不可：名字被装饰或调用约定
/// 不对，宿主看到的就是"导出不存在"，与没写这个函数没区别。
///
/// `unsafe fn` 是**契约**而不是 ABI：三个参数都是 COM 保证有效的裸指针
/// （调用方必须遵守），Rust 侧把它标成 unsafe 才能表达这一点；导出名、调用
/// 约定与 ABI 都不变。
///
/// # Safety
///
/// 只能由 COM 以本 DLL 的导出表调用：`rclsid`/`riid` 必须指向有效的 `GUID`，
/// `ppv` 必须指向可写的 `*mut c_void`。任一为空时函数返回 `E_POINTER`，不会
/// 解引用空指针。
#[unsafe(no_mangle)]
pub unsafe extern "system" fn DllGetClassObject(
    rclsid: *const GUID,
    riid: *const GUID,
    ppv: *mut *mut c_void,
) -> HRESULT {
    com_exit(|| {
        if rclsid.is_null() || riid.is_null() || ppv.is_null() {
            return Err(E_POINTER.into());
        }
        // SAFETY: rclsid 非空且由 COM 保证指向合法 GUID。
        if unsafe { *rclsid } != parse_guid(CLSID_TEXT_SERVICE)? {
            // **必须**是 CLASS_E_CLASSNOTAVAILABLE（不是 E_FAIL）：这是 COM 规定的
            // "我这里没有这个类"，宿主据此继续往别处找；E_FAIL 会被当成真错误。
            return Err(CLASS_E_CLASSNOTAVAILABLE.into());
        }
        let factory: IClassFactory = ClassFactory::new().into();
        // SAFETY: ppv 非空（上面判过）；factory 在本次调用期间存活。
        unsafe { *ppv = core::ptr::null_mut() };
        let hr = unsafe { factory.query(riid, ppv) };
        hr.ok() // "QueryInterface 失败"当普通错误往上抛，由 com_exit 转成 HRESULT
    })
}

/// `DllCanUnloadNow`：`S_OK` = 可以卸载，`S_FALSE` = 还有活动对象。
///
/// 这里**必须是真判断**。此前是恒 `S_OK` 的占位 —— 在没有真对象时无害，一旦
/// `DllGetClassObject` 开始发对象就是崩溃：COM 会在我们还持有对象时卸载 DLL，
/// 之后任何一次 vtable 调用都跳进已释放的内存（崩在宿主进程里）。
/// 计数与依据见 `dll.rs`。不套 `guard`：读一个原子变量，无分配无锁，panic 不了。
#[unsafe(no_mangle)]
pub extern "system" fn DllCanUnloadNow() -> HRESULT {
    if dll_can_unload() { S_OK } else { S_FALSE }
}

/// `DllRegisterServer`：`regsvr32 opi_tsf.dll` 调它。
///
/// **需要管理员权限**：TSF 侧注册写在 `HKLM\SOFTWARE\Microsoft\CTF` 下。非管理员
/// 跑 regsvr32 时 `HKCR` 的写入会被静默重定向到 HKCU（COM 部分"看似成功"），
/// 而 TSF 那几个 API 会失败 —— 于是整体返回失败、regsvr32 报错。这是有意的：
/// 宁可响亮地失败，也不要"注册成功但输入法不出现"。
#[unsafe(no_mangle)]
pub extern "system" fn DllRegisterServer() -> HRESULT {
    // 固定路径的注册日志：`regsvr32 /s` 只给退出码，Inno 的安装日志又埋在
    // %TEMP% 里 —— 键盘不出现时这是用户/诊断脚本唯一能直接读到的失败原因。
    reset_register_log();
    let result = guard(register);
    if let Err(e) = &result {
        log_register_failure("DllRegisterServer", e);
    }
    result.map_or_else(|e| e.code(), |()| S_OK)
}

/// 注册日志落点：安装目录根 `<install>\tsf-register.log`（Program Files 仅管理员可写，
/// 避免 %ProgramData%\opi 被普通用户预建符号链接后由提权 regsvr32 写入）。
fn register_log_path() -> std::path::PathBuf {
    if let Ok(dll) = own_module_path() {
        let dll = PathBuf::from(dll);
        if let Some(install) = dll.parent().and_then(Path::parent) {
            return install.join("tsf-register.log");
        }
    }
    std::env::temp_dir().join("opi-tsf-register.log")
}

/// 记一行注册失败。**任何失败都不影响注册结果** —— 日志写不进去时静默放弃。
/// 非致命步骤（图标回退、HKCU 启用位、能力类别）也用它，便于诊断脚本一并读回。
pub(crate) fn log_register_failure(stage: &str, err: &windows::core::Error) {
    let path = register_log_path();
    if let Some(dir) = path.parent() {
        let _ = std::fs::create_dir_all(dir);
    }
    let line = format!("{stage}: HRESULT 0x{:08X}\r\n", err.code().0 as u32);
    let _ = std::fs::OpenOptions::new()
        .create(true)
        .append(true)
        .open(&path)
        .and_then(|mut f| std::io::Write::write_all(&mut f, line.as_bytes()));
}

/// 每次注册前清掉上一轮的结果：过期的失败行比没有日志更误导。
fn reset_register_log() {
    let _ = std::fs::remove_file(register_log_path());
}

/// `DllUnregisterServer`：`regsvr32 /u opi_tsf.dll` 调它。与 `register` 逆序。
#[unsafe(no_mangle)]
pub extern "system" fn DllUnregisterServer() -> HRESULT {
    com_exit(unregister)
}

/// 本 DLL 的全路径 —— 写进 `InprocServer32` 默认值的那一份。
///
/// **不能用 `GetModuleFileNameW(None, …)`**：那返回的是**宿主 EXE** 的路径
/// （regsvr32.exe）。写进注册表等于让 COM 去加载宿主程序 —— regsvr32 报成功，
/// 输入法却永远出现不了。要拿自己的 HMODULE 只有"按地址反查"这一招：传本模块内
/// 一个函数的地址 + `FROM_ADDRESS`。`UNCHANGED_REFCOUNT` = 只查不加模块引用计数。
pub(crate) fn own_module_path() -> Result<String> {
    let mut hmod = HMODULE::default();
    // SAFETY: DllRegisterServer 是本 DLL 内的函数，其地址必然落在本模块内；
    // hmod 是有效的输出位置。函数项先转函数指针再转数据指针。
    unsafe {
        GetModuleHandleExW(
            GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
            PCWSTR(DllRegisterServer as extern "system" fn() -> HRESULT as *const u16),
            &mut hmod,
        )?;
    }
    // 32768 = Win32 的路径长度上限（含结尾 NUL），远超任何实际 DLL 路径。
    let mut buf = vec![0u16; 32768];
    let n = unsafe { GetModuleFileNameW(Some(hmod), &mut buf) };
    // n == 0 是失败；n == buf.len() 是"被截断"（Win32 的返回语义）—— 截断的路径
    // 写进注册表会让 COM 加载不到东西，所以也当失败，不静默接受。
    if n == 0 || n as usize >= buf.len() {
        return Err(E_FAIL.into());
    }
    Ok(String::from_utf16_lossy(&buf[..n as usize]))
}

/// 本 DLL 所在目录 —— 词库探测的第二候选（见 `dict_path::candidates`）。
/// 安装包把 `app\luna.opid` 放在这里（`desktop/build.gradle.kts` 的 JPackage
/// `files` 集合），所以装完即命中，不依赖环境变量或用户手工送货。
///
/// 复用自己的模块路径：`own_module_path` 本来就要求"按地址反查"（不能拿宿主 EXE
/// 的路径），而**不能**用当前工作目录 —— 宿主进程的 CWD 是用户当时在哪儿，
/// 与我们的安装目录无关。
///
/// 拿不到路径 → `None`：跳过该候选继续下一个，**不是**错误（词库少一个候选
/// 不该让输入法整个不见；反正还有 %LOCALAPPDATA% 与内置回退）。
fn dll_dir() -> Option<PathBuf> {
    let p = own_module_path().ok()?;
    Path::new(&p).parent().map(Path::to_path_buf)
}
