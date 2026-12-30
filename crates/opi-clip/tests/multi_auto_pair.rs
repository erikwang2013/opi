// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

//! 一对多自动配对：三台设备同时发现时，一台设备要与另外两台都完成自动配对、
//! 建立会话并互相广播文本（覆盖同 IP 多实例并发配对，不再被 per-IP 3 秒限速串行化）。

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

#[test]
fn three_devices_auto_pair_and_sync_mesh() {
    if local_ipv4().is_none() {
        return;
    }
    let port = NEXT_PORT.fetch_add(1, Ordering::Relaxed);
    let (a, dir_a) = start("multi-a", port);
    let (b, dir_b) = start("multi-b", port);
    let a_id = a.local_instance_id();
    let b_id = b.local_instance_id();
    // 先让 a/b 自动配对成一台已在线设备，再接入第三台（一对多：新设备同时配对多台）。
    wait_until(WAIT, || {
        a.peers()
            .iter()
            .any(|peer| peer.instance_id == b_id && peer.trusted && peer.connected)
            && b.peers()
                .iter()
                .any(|peer| peer.instance_id == a_id && peer.trusted && peer.connected)
    });
    let (c, dir_c) = start("multi-c", port);
    let c_id = c.local_instance_id();

    // 每台设备都要与其余两台同时在线：一对多自动配对（不是只连上一台）。
    wait_until(WAIT, || {
        let a_ok = a
            .peers()
            .iter()
            .filter(|peer| {
                peer.trusted
                    && peer.connected
                    && (peer.instance_id == b_id || peer.instance_id == c_id)
            })
            .count()
            == 2;
        let b_ok = b
            .peers()
            .iter()
            .filter(|peer| {
                peer.trusted
                    && peer.connected
                    && (peer.instance_id == a_id || peer.instance_id == c_id)
            })
            .count()
            == 2;
        let c_ok = c
            .peers()
            .iter()
            .filter(|peer| {
                peer.trusted
                    && peer.connected
                    && (peer.instance_id == a_id || peer.instance_id == b_id)
            })
            .count()
            == 2;
        a_ok && b_ok && c_ok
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
