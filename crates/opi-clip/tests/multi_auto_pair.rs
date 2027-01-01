// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 一对多配对与在线：三台设备逐对手动核对 SAS 配对后，每台都与其余两台同时在线、
//! 互相广播文本（覆盖同 IP 多实例并发配对，不再被 per-IP 3 秒限速串行化）。

use opi_clip::{ClipConfig, ClipEvent, ClipNode};
use std::fs;
use std::net::{Ipv4Addr, UdpSocket};
use std::path::PathBuf;
use std::sync::atomic::{AtomicU16, AtomicU32, Ordering};
use std::thread;
use std::time::{Duration, Instant};

const WAIT: Duration = Duration::from_secs(20);

static NEXT_PORT: AtomicU16 = AtomicU16::new(48610);
static NEXT_DIR: AtomicU32 = AtomicU32::new(0);

fn local_ipv4() -> Option<Ipv4Addr> {
    let probe = UdpSocket::bind((Ipv4Addr::UNSPECIFIED, 0)).ok()?;
    probe.connect((Ipv4Addr::new(8, 8, 8, 8), 80)).ok()?;
    match probe.local_addr().ok()?.ip() {
        std::net::IpAddr::V4(ip) => Some(ip),
        std::net::IpAddr::V6(_) => None,
    }
}

fn start(tag: &str, port: u16) -> (ClipNode, PathBuf) {
    let n = NEXT_DIR.fetch_add(1, Ordering::Relaxed);
    let dir = std::env::temp_dir().join(format!("opi-clip-multi-{tag}-{}-{n}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    let mut config = ClipConfig::new(&dir);
    config.discovery_port = port;
    config.device_name = tag.into();
    config.auto_connect = true;
    config.advertise_ipv4 = local_ipv4();
    let node = ClipNode::start(config).unwrap();
    (node, dir)
}

fn wait_until(timeout: Duration, mut check: impl FnMut() -> bool) {
    let deadline = Instant::now() + timeout;
    while !check() {
        assert!(Instant::now() < deadline, "condition timed out");
        thread::sleep(Duration::from_millis(20));
    }
}

fn wait_received(node: &ClipNode, text: &str) {
    let deadline = Instant::now() + WAIT;
    loop {
        while let Some(event) = node.poll_event() {
            if matches!(event, ClipEvent::ClipboardReceived { text: got, .. } if got == text) {
                return;
            }
        }
        assert!(Instant::now() < deadline, "text not received: {text}");
        thread::sleep(Duration::from_millis(20));
    }
}

fn wait_prompt(node: &ClipNode, peer_id: opi_clip::InstanceId) {
    let deadline = Instant::now() + WAIT;
    loop {
        while let Some(event) = node.poll_event() {
            if matches!(event, ClipEvent::PairingPrompt { instance_id, .. } if instance_id == peer_id)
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
    a.pair(b_id).unwrap();
    wait_prompt(a, b_id);
    wait_prompt(b, a_id);
    a.confirm_pairing(b_id, true).unwrap();
    b.confirm_pairing(a_id, true).unwrap();
    wait_until(WAIT, || {
        a.peers()
            .iter()
            .any(|peer| peer.instance_id == b_id && peer.trusted && peer.connected)
            && b.peers()
                .iter()
                .any(|peer| peer.instance_id == a_id && peer.trusted && peer.connected)
    });
}

#[test]
fn three_devices_pair_and_sync_mesh() {
    if local_ipv4().is_none() {
        return;
    }
    let port = NEXT_PORT.fetch_add(1, Ordering::Relaxed);
    let (a, dir_a) = start("multi-a", port);
    let (b, dir_b) = start("multi-b", port);
    let a_id = a.local_instance_id();
    let b_id = b.local_instance_id();
    wait_until(WAIT, || {
        a.peers().iter().any(|peer| peer.instance_id == b_id)
            && b.peers().iter().any(|peer| peer.instance_id == a_id)
    });
    pair_nodes(&a, &b);
    // 等过每 IP 3 秒的配对提示限速窗，再让同一 IP 上的下一台设备发起配对。
    thread::sleep(Duration::from_millis(3100));
    let (c, dir_c) = start("multi-c", port);
    let c_id = c.local_instance_id();
    wait_until(WAIT, || {
        a.peers().iter().any(|peer| peer.instance_id == c_id)
            && c.peers().iter().any(|peer| peer.instance_id == a_id)
    });
    pair_nodes(&a, &c);
    thread::sleep(Duration::from_millis(3100));
    wait_until(WAIT, || {
        b.peers().iter().any(|peer| peer.instance_id == c_id)
            && c.peers().iter().any(|peer| peer.instance_id == b_id)
    });
    pair_nodes(&b, &c);

    // 每台设备都要与其余两台同时在线（一对多：不是只连上一台）。
    wait_until(WAIT, || {
        let count_for = |node: &ClipNode, x: opi_clip::InstanceId, y: opi_clip::InstanceId| {
            node.peers()
                .iter()
                .filter(|peer| {
                    peer.trusted
                        && peer.connected
                        && (peer.instance_id == x || peer.instance_id == y)
                })
                .count()
        };
        count_for(&a, b_id, c_id) == 2
            && count_for(&b, a_id, c_id) == 2
            && count_for(&c, a_id, b_id) == 2
    });

    // 一台发布文本，另外两台都要收到（广播给全部已配对会话）。
    let outcome = a.publish_text("mesh hello").unwrap();
    assert!(matches!(
        outcome,
        opi_clip::PublishOutcome::Published { peers: 2, .. }
    ));
    wait_received(&b, "mesh hello");
    wait_received(&c, "mesh hello");

    a.stop();
    b.stop();
    c.stop();
    for dir in [dir_a, dir_b, dir_c] {
        let _ = fs::remove_dir_all(dir);
    }
}
