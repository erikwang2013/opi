// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

//! 配置与所有持久化文件的原子写。剪贴板内容不落盘，只有身份、配置、信任表。

use crate::ClipError;
use crate::types::{DEFAULT_DISCOVERY_PORT, now_ms};
use serde::{Deserialize, Serialize};
use std::fs::{self, File, OpenOptions};
use std::io::{self, Write};
use std::path::{Path, PathBuf};

#[derive(Clone, Debug, PartialEq, Eq, Serialize, Deserialize)]
pub struct ClipConfig {
    /// 身份/信任/配置文件的目录（由各端传入应用私有目录）。
    pub data_dir: PathBuf,
    /// 0 表示由系统分配临时端口；beacon 里通告实际端口。
    #[serde(default)]
    pub tcp_port: u16,
    #[serde(default = "default_discovery_port")]
    pub discovery_port: u16,
    /// 仅用于配对界面显示与信任表记录，不参与发现广播。
    #[serde(default)]
    pub device_name: String,
    /// 本机在**局域网**里的 IPv4（由各端传入 Wi-Fi/以太网地址）。用于定向广播、
    /// 组播出口与 /24 探测；不传则退回默认出口地址（VPN/双网卡时可能选错）。
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub advertise_ipv4: Option<std::net::Ipv4Addr>,
    /// 本机局域网地址的 IPv4 前缀长度（如 /24 = 24）。用于按真实子网发广播；
    /// 不传则按 /24 处理（家宽最常见）。
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub advertise_prefix: Option<u8>,
    /// 发现到同一局域网的 opi 设备后自动配对并建立会话（默认开，TOFU）。
    /// 仅当对端在发现里通告 `CAP_AUTO_PAIR` 且静态公钥指纹与发现记录一致时
    /// 才跳过 6 位 SAS 确认；其余情况一律回落手动确认。
    #[serde(default = "default_auto_connect")]
    pub auto_connect: bool,
}

fn default_auto_connect() -> bool {
    true
}

fn default_discovery_port() -> u16 {
    DEFAULT_DISCOVERY_PORT
}

impl ClipConfig {
    pub fn new(data_dir: impl Into<PathBuf>) -> Self {
        Self {
            data_dir: data_dir.into(),
            tcp_port: 0,
            discovery_port: DEFAULT_DISCOVERY_PORT,
            device_name: String::from("Opi"),
            advertise_ipv4: None,
            advertise_prefix: None,
            auto_connect: true,
        }
    }

    pub(crate) fn validate(&self) -> Result<(), ClipError> {
        if self.data_dir.as_os_str().is_empty() {
            return Err(ClipError::invalid("data_dir is empty"));
        }
        if self.discovery_port == 0 {
            return Err(ClipError::invalid("discovery_port must be non-zero"));
        }
        if !device_name_valid(&self.device_name) {
            return Err(ClipError::invalid(
                "device_name must be 1..=64 bytes of Chinese characters, ASCII letters, digits, '-' or '_'",
            ));
        }
        Ok(())
    }

    pub fn load(path: &Path) -> Result<Self, ClipError> {
        let bytes = fs::read(path)?;
        let config: Self = serde_json::from_slice(&bytes)
            .map_err(|e| ClipError::invalid(format!("config file: {e}")))?;
        config.validate()?;
        Ok(config)
    }

    pub fn save(&self, path: &Path) -> Result<(), ClipError> {
        self.validate()?;
        let bytes = serde_json::to_vec(self)
            .map_err(|e| ClipError::invalid(format!("config encode: {e}")))?;
        atomic_write(path, &bytes, 0o600)?;
        Ok(())
    }
}

/// 设备名：只允许中文、英文字母、数字、短横线（`-`/`－`）和下划线（`_`/`＿`），
/// 1..=64 UTF-8 字节。空格/其他标点/emoji 都不行 —— 各端默认名（主机名、机型）
/// 必须先按同一规则清洗。
pub fn device_name_valid(name: &str) -> bool {
    if name.is_empty() || name.len() > 64 {
        return false;
    }
    name.chars().all(|c| {
        c.is_ascii_alphanumeric()
            || matches!(c, '-' | '－' | '_' | '＿')
            || matches!(
                c as u32,
                0x3400..=0x4DBF   // CJK Extension A
                | 0x4E00..=0x9FFF // CJK Unified Ideographs
                | 0xF900..=0xFAFF // CJK Compatibility Ideographs
                | 0x20000..=0x2FA1F // Extensions B–F
            )
    })
}

/// 同目录临时文件 → fsync → rename，避免掉电留下半截身份/信任表。
/// 目录 fsync 失败不报错：rename 已完成，文件内容至少是完整的。
pub(crate) fn atomic_write(path: &Path, bytes: &[u8], mode: u32) -> io::Result<()> {
    let parent = match path.parent() {
        Some(p) if !p.as_os_str().is_empty() => p,
        _ => Path::new("."),
    };
    fs::create_dir_all(parent)?;
    let file_name = path
        .file_name()
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "path has no file name"))?;
    let nonce = format!("{}.{}", std::process::id(), now_ms());
    let tmp = parent.join(format!(".{}.tmp.{nonce}", file_name.to_string_lossy()));

    let result = (|| {
        let mut options = OpenOptions::new();
        options.write(true).create_new(true);
        #[cfg(unix)]
        {
            use std::os::unix::fs::OpenOptionsExt;
            options.mode(mode);
        }
        #[cfg(not(unix))]
        let _ = mode;

        let mut file = options.open(&tmp)?;
        file.write_all(bytes)?;
        file.sync_all()?;
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            fs::set_permissions(&tmp, fs::Permissions::from_mode(mode))?;
        }
        fs::rename(&tmp, path)?;
        if let Ok(dir) = File::open(parent) {
            let _ = dir.sync_all();
        }
        Ok(())
    })();

    if result.is_err() {
        let _ = fs::remove_file(&tmp);
    }
    result
}

#[cfg(test)]
pub(crate) fn temp_dir(tag: &str) -> PathBuf {
    static COUNTER: std::sync::atomic::AtomicU32 = std::sync::atomic::AtomicU32::new(0);
    let n = COUNTER.fetch_add(1, std::sync::atomic::Ordering::Relaxed);
    let dir = std::env::temp_dir().join(format!("opi-clip-{tag}-{}-{n}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    dir
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn config_roundtrip_and_mode() {
        let dir = temp_dir("config");
        let path = dir.join("config.json");
        let config = ClipConfig {
            data_dir: dir.clone(),
            tcp_port: 0,
            discovery_port: 45999,
            device_name: "书房".into(),
            advertise_ipv4: None,
            advertise_prefix: None,
            auto_connect: true,
        };
        config.save(&path).unwrap();
        assert_eq!(ClipConfig::load(&path).unwrap(), config);
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            assert_eq!(
                fs::metadata(&path).unwrap().permissions().mode() & 0o777,
                0o600
            );
        }
        let _ = fs::remove_dir_all(dir);
    }

    #[test]
    fn device_name_allows_chinese_letters_digits_and_dashes() {
        for ok in [
            "书房",
            "Erik的Pixel8",
            "OPI123",
            "设备2",
            "书房-2",
            "书房－2",
            "书房_2",
            "书房＿2",
            "DESKTOP-ABC",
        ] {
            assert!(device_name_valid(ok), "{ok}");
        }
        for bad in ["", "Erik's iPhone", "书房 2", "小欧🙂", "a.b", "１２３"] {
            assert!(!device_name_valid(bad), "{bad}");
        }
        assert!(!device_name_valid(&"桌".repeat(22))); // 66 bytes
        assert!(device_name_valid(&"桌".repeat(21))); // 63 bytes
    }

    #[test]
    fn auto_connect_defaults_on() {
        assert!(ClipConfig::new("/tmp/x").auto_connect);
        let parsed: ClipConfig = serde_json::from_str(r#"{"data_dir":"/tmp/x"}"#).unwrap();
        assert!(parsed.auto_connect, "同版本默认自动配对（TOFU）");
    }

    #[test]
    fn config_rejects_invalid_device_name() {
        let mut config = ClipConfig::new("/tmp/x");
        config.device_name = "DESKTOP ABC".into();
        assert!(config.validate().is_err());
        config.device_name = "书桌".into();
        assert!(config.validate().is_ok());
    }

    #[test]
    fn config_rejects_zero_discovery_port() {
        let mut config = ClipConfig::new("/tmp/x");
        config.discovery_port = 0;
        assert!(config.validate().is_err());
    }

    #[test]
    fn atomic_write_replaces_content() {
        let dir = temp_dir("atomic");
        let path = dir.join("f");
        atomic_write(&path, b"one", 0o600).unwrap();
        atomic_write(&path, b"two", 0o600).unwrap();
        assert_eq!(fs::read(&path).unwrap(), b"two");
        let _ = fs::remove_dir_all(dir);
    }
}
