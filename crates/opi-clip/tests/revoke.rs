// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 撤销是持久的；模拟重装（删除 trust.json、保留 identity）后仍能自动恢复。

use opi_clip::{ClipConfig, ClipEvent, ClipNode};
use std::fs;
use std::net::UdpSocket;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU16, AtomicU32, Ordering};
use std::thread;
use std::time::{Duration, Instant};

const WAIT: Duration = Duration::from_secs(20);

static NEXT_PORT: AtomicU16 = AtomicU16::new(48710);
static NEXT_DIR: AtomicU32 = AtomicU32::new(0);

fn temp_dir(tag: &str) -> PathBuf {
    let n = NEXT_DIR.fetch_add(1, Ordering::Relaxed);
    let dir =
        std::env::temp_dir().join(format!("opi-clip-revoke-{tag}-{}-{n}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn start_in(dir: &Path, name: &str, port: u16) -> ClipNode {
    let mut config = ClipConfig::new(dir);
    config.discovery_port = port;
    config.device_name = name.into();
    config.auto_connect = true;
    ClipNode::start(config).unwrap()
}

fn wait_until(timeout: Duration, mut check: impl FnMut() -> bool) {
    let deadline = Instant::now() + timeout;
    while !check() {
        assert!(Instant::now() < deadline, "condition timed out");
        thread::sleep(Duration::from_millis(20));
    }
}

fn wait_prompt(node: &ClipNode, peer: opi_clip::InstanceId) {
    let deadline = Instant::now() + WAIT;
    loop {
        while let Some(event) = node.poll_event() {
            if matches!(event, ClipEvent::PairingPrompt { instance_id, .. } if instance_id == peer)
            {
                return;
            }
        }
        assert!(Instant::now() < deadline, "pairing prompt timed out");
        thread::sleep(Duration::from_millis(20));
    }
}

fn pair_nodes(a: &ClipNode, b: &ClipNode) {
    let a_id = a.local_instance_id();
    let b_id = b.local_instance_id();
    wait_until(WAIT, || {
        a.peers().iter().any(|p| p.instance_id == b_id)
            && b.peers().iter().any(|p| p.instance_id == a_id)
    });
    a.pair(b_id).unwrap();
    wait_prompt(a, b_id);
    wait_prompt(b, a_id);
    a.confirm_pairing(b_id, true).unwrap();
    b.confirm_pairing(a_id, true).unwrap();
    wait_until(WAIT * 2, || {
        a.peers()
            .iter()
            .any(|p| p.instance_id == b_id && p.connected && p.trusted)
            && b.peers()
                .iter()
                .any(|p| p.instance_id == a_id && p.connected && p.trusted)
    });
}

#[test]
fn reinstall_after_trust_file_reset_requires_confirmation() {
    if UdpSocket::bind(("0.0.0.0", 0))
        .and_then(|s| s.connect(("8.8.8.8", 80)))
        .is_err()
    {
        return;
    }
    let port = NEXT_PORT.fetch_add(1, Ordering::Relaxed);
    let dir_a = temp_dir("a");
    let dir_b = temp_dir("b");
    let a = start_in(&dir_a, "revokeA", port);
    let b = start_in(&dir_b, "revokeB", port);
    let a_id = a.local_instance_id();
    let b_id = b.local_instance_id();
    pair_nodes(&a, &b);

    // 模拟 B 重装：停止并删掉信任表（保留 identity），不调用 forget_peer。
    b.stop();
    fs::remove_file(dir_b.join("trust.json")).unwrap();
    let b = start_in(&dir_b, "revokeB", port);
    // 信任表丢失的一侧必须重新确认 SAS；已信任的一侧不会自动替它信任。
    let deadline = Instant::now() + WAIT * 2;
    let mut prompted = false;
    while !prompted {
        while let Some(event) = b.poll_event() {
            if matches!(event, ClipEvent::PairingPrompt { instance_id, .. } if instance_id == a_id)
            {
                prompted = true;
            }
        }
        assert!(
            Instant::now() < deadline,
            "reinstalled side must ask for pairing confirmation"
        );
        thread::sleep(Duration::from_millis(20));
    }
    b.confirm_pairing(a_id, true).unwrap();
    wait_until(WAIT * 2, || {
        a.peers()
            .iter()
            .any(|p| p.instance_id == b_id && p.connected && p.trusted)
            && b.peers()
                .iter()
                .any(|p| p.instance_id == a_id && p.connected && p.trusted)
    });

    a.stop();
    b.stop();
    let _ = fs::remove_dir_all(dir_a);
    let _ = fs::remove_dir_all(dir_b);
}

#[test]
fn auto_connect_never_auto_trusts_unknown_devices() {
    if UdpSocket::bind(("0.0.0.0", 0))
        .and_then(|s| s.connect(("8.8.8.8", 80)))
        .is_err()
    {
        return;
    }
    let port = NEXT_PORT.fetch_add(1, Ordering::Relaxed);
    let dir_a = temp_dir("notrust-a");
    let dir_b = temp_dir("notrust-b");
    let a = start_in(&dir_a, "notrustA", port);
    let b = start_in(&dir_b, "notrustB", port);
    let a_id = a.local_instance_id();
    let b_id = b.local_instance_id();
    wait_until(WAIT, || {
        a.peers().iter().any(|p| p.instance_id == b_id)
            && b.peers().iter().any(|p| p.instance_id == a_id)
    });
    thread::sleep(Duration::from_millis(1200));
    for node in [&a, &b] {
        while node.poll_event().is_some() {}
    }
    assert!(
        a.peers()
            .iter()
            .all(|peer| peer.instance_id != b_id || !peer.trusted),
        "unknown device must not be auto-trusted"
    );
    assert!(
        b.peers()
            .iter()
            .all(|peer| peer.instance_id != a_id || !peer.trusted),
        "unknown device must not be auto-trusted"
    );
    assert!(!dir_a.join("trust.json").exists());
    assert!(!dir_b.join("trust.json").exists());
    a.stop();
    b.stop();
    let _ = fs::remove_dir_all(dir_a);
    let _ = fs::remove_dir_all(dir_b);
}
