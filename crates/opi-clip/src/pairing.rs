// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

//! Noise_XX 配对 + 6 位 SAS 人工确认。双方都确认后才写 trust store。
//! SAS 由握手 transcript 派生；真实身份绑定由 Noise 静态公钥完成。

use crate::ClipError;
use crate::crypto;
use crate::frame::{LinkHeader, LinkMode, read_frame_blocking, write_frame};
use crate::net::TimedStream;
use crate::node::NodeInner;
use crate::noise::{self, PairHandshake};
use crate::trust::TrustedPeer;
use crate::types::{ClipEvent, InstanceId, PAIRING_TIMEOUT, PROTOCOL_VERSION, unix_secs};
use crate::wire::{self, Wire};
use std::io::{Read, Write};
use std::net::{IpAddr, SocketAddr, TcpStream};
use std::sync::Arc;
use std::sync::mpsc::{self, RecvTimeoutError};
use std::time::{Duration, Instant};

const CONNECT_TIMEOUT: Duration = Duration::from_secs(3);
const IO_TIMEOUT: Duration = Duration::from_secs(5);
const MAX_NAME_BYTES: usize = 128;
/// 自动配对前等待发现表补齐对端（多台设备先后上线时，发起方比接收方先看到自己）。
const AUTO_DISCOVERY_WAIT: Duration = Duration::from_secs(6);

struct PairOutcome {
    trusted: bool,
    reason: Option<String>,
}

/// 自动配对只允许：本端开启 auto_connect、对端在发现表中、静态公钥指纹一致，
/// 且对端通告 CAP_AUTO_PAIR。其余情况一律回落手动 SAS 确认。
///
/// 发起方刚发现新设备就立刻连 TCP，而接收方可能还没收到对方下一轮 beacon
/// （多设备先后上线时常见）：先等最多 [`AUTO_DISCOVERY_WAIT`] 让发现表补齐该对端，
/// 再按「发现表能力位 + 指纹」裁决；已信任设备直接按信任表指纹裁决。
fn auto_ok(inner: &Arc<NodeInner>, peer: InstanceId, remote_static: &[u8]) -> bool {
    if !inner.config.auto_connect {
        return false;
    }
    let fingerprint = crypto::fingerprint(remote_static);
    let deadline = Instant::now() + AUTO_DISCOVERY_WAIT;
    loop {
        {
            let core = inner.lock();
            if core.trust.is_revoked(peer) {
                return false;
            }
            if let Some(trusted) = core.trust.get(peer) {
                return trusted.fingerprint == fingerprint;
            }
            if let Some(discovered) = core.discovered.get(&peer) {
                return discovered.capabilities & crate::types::CAP_AUTO_PAIR != 0
                    && discovered.fingerprint == fingerprint;
            }
        }
        if inner.is_stopped() || Instant::now() >= deadline {
            return false;
        }
        std::thread::sleep(Duration::from_millis(20));
    }
}

pub(crate) fn run_initiator(inner: Arc<NodeInner>, peer: InstanceId, addr: SocketAddr) {
    let outcome = match initiate(&inner, peer, addr) {
        Ok(outcome) => outcome,
        Err(error) => PairOutcome {
            trusted: false,
            reason: Some(error.to_string()),
        },
    };
    finish(&inner, peer, outcome);
}

pub(crate) fn run_responder(
    inner: Arc<NodeInner>,
    mut stream: TimedStream,
    header: LinkHeader,
    source: IpAddr,
) {
    let peer = header.initiator;
    // 未认证失败不写退避/不发事件，避免攻击者借受信任 ID 污染状态。
    if let Ok(outcome) = respond(&inner, &mut stream, peer, source) {
        finish(&inner, peer, outcome);
    }
}

fn finish(inner: &Arc<NodeInner>, peer: InstanceId, outcome: PairOutcome) {
    {
        let mut core = inner.lock();
        core.pairing_attempts.remove(&peer);
        if outcome.trusted {
            // 重配成功后必须清掉退避：supervisor 看到 attempts>=2 会再次走
            // 「重配」分支，永远轮不到建会话。旧实现因此会在双方已重新信任后
            // 反复配对，表现为 40 秒都连不上。
            core.backoff.remove(&peer);
        }
    }
    if !outcome.trusted {
        // 自动连接失败时别每 100ms 重试一次；与断线重连共用退避表。
        inner.schedule_backoff(peer);
    }
    inner.emit(ClipEvent::PairingFinished {
        instance_id: peer,
        trusted: outcome.trusted,
        reason: outcome.reason,
    });
}

fn initiate(
    inner: &Arc<NodeInner>,
    peer: InstanceId,
    addr: SocketAddr,
) -> Result<PairOutcome, ClipError> {
    // 已信任设备的期望公钥取信任表（不从发现表读，信标可伪造）。
    let expected = {
        let core = inner.lock();
        if let Some(trusted) = core.trust.get(peer) {
            trusted.fingerprint
        } else {
            core.discovered
                .get(&peer)
                .map(|discovered| discovered.fingerprint)
                .ok_or(ClipError::PeerNotFound)?
        }
    };
    let own = inner.identity.instance_id;
    let mut stream = TcpStream::connect_timeout(&addr, CONNECT_TIMEOUT)?;
    configure(&stream)?;
    write_frame(
        &mut stream,
        &LinkHeader {
            mode: LinkMode::Pairing,
            initiator: own,
            responder: peer,
        }
        .encode(),
    )?;

    let prologue = crypto::prologue(2, own, peer);
    let handshake = noise::xx_initiator(&mut stream, &inner.identity, &prologue)?;
    if crypto::fingerprint(&handshake.remote_static) != expected {
        return Err(ClipError::invalid(
            "peer static key does not match discovery",
        ));
    }
    let PairHandshake {
        transport,
        remote_static,
        handshake_hash,
    } = handshake;
    let mut transport = transport;
    let peer_name = exchange_info(
        &mut stream,
        &mut transport,
        own,
        &inner.config.device_name,
        peer,
    )?;

    let code = crypto::sas(&prologue, &handshake_hash);
    let local_accept = prompt(
        inner,
        peer,
        &peer_name,
        &code,
        false,
        auto_ok(inner, peer, &remote_static),
        addr.ip(),
    )?;
    stream.set_read_timeout(Some(PAIRING_TIMEOUT + Duration::from_secs(5)))?;
    send_wire(
        &mut stream,
        &mut transport,
        &Wire::PairDecision {
            accept: local_accept,
        },
    )?;
    let peer_accept = read_decision(&mut stream, &mut transport)?;
    complete(
        inner,
        peer,
        peer_name,
        remote_static,
        local_accept,
        peer_accept,
    )
}

fn respond(
    inner: &Arc<NodeInner>,
    stream: &mut TimedStream,
    peer: InstanceId,
    source: IpAddr,
) -> Result<PairOutcome, ClipError> {
    let own = inner.identity.instance_id;
    let prologue = crypto::prologue(2, peer, own);
    let handshake = noise::xx_responder(stream, &inner.identity, &prologue)?;
    let PairHandshake {
        transport,
        remote_static,
        handshake_hash,
    } = handshake;
    let mut transport = transport;
    let peer_name = exchange_info(stream, &mut transport, own, &inner.config.device_name, peer)?;
    // 握手/信息交换完成：解除总截止时间，等待用户确认 SAS 期间不能断开。
    stream.clear_deadline(PAIRING_TIMEOUT + Duration::from_secs(5));

    let fingerprint = crypto::fingerprint(&remote_static);
    validate_responder_peer(inner, peer, &fingerprint)?;
    {
        let mut core = inner.lock();
        if !core.pairing_attempts.insert(peer) {
            return Err(ClipError::Busy("pairing already in progress".into()));
        }
    }
    let outcome = (|| -> Result<PairOutcome, ClipError> {
        let code = crypto::sas(&prologue, &handshake_hash);
        let local_accept = prompt(
            inner,
            peer,
            &peer_name,
            &code,
            true,
            auto_ok(inner, peer, &remote_static),
            source,
        )?;
        send_wire(
            stream,
            &mut transport,
            &Wire::PairDecision {
                accept: local_accept,
            },
        )?;
        let peer_accept = read_decision(stream, &mut transport)?;
        complete(
            inner,
            peer,
            peer_name,
            remote_static,
            local_accept,
            peer_accept,
        )
    })();
    if outcome.is_err() {
        inner.lock().pairing_attempts.remove(&peer);
    }
    outcome
}

/// 应答方先核对 Noise 静态公钥与已知身份记录，防止伪造 ID 触发弹窗或退避。
fn validate_responder_peer(
    inner: &Arc<NodeInner>,
    peer: InstanceId,
    fingerprint: &crate::types::Fingerprint,
) -> Result<(), ClipError> {
    let core = inner.lock();
    if core
        .trust
        .get(peer)
        .is_some_and(|trusted| trusted.fingerprint != *fingerprint)
        || (!core.trust.contains(peer)
            && core
                .discovered
                .get(&peer)
                .is_some_and(|discovered| discovered.fingerprint != *fingerprint))
    {
        return Err(ClipError::invalid("peer static key mismatch"));
    }
    Ok(())
}

fn complete(
    inner: &Arc<NodeInner>,
    peer: InstanceId,
    peer_name: String,
    remote_static: Vec<u8>,
    local_accept: bool,
    peer_accept: bool,
) -> Result<PairOutcome, ClipError> {
    if !local_accept {
        return Ok(PairOutcome {
            trusted: false,
            reason: Some("declined locally".into()),
        });
    }
    if !peer_accept {
        return Ok(PairOutcome {
            trusted: false,
            reason: Some("declined by peer".into()),
        });
    }
    // 自动连接下不接受静态公钥轮换：换钥必须用户先移除设备再手动配对。
    if inner.config.auto_connect
        && let Some(existing) = inner.lock().trust.get(peer).cloned()
        && existing.public_key != remote_static
    {
        return Ok(PairOutcome {
            trusted: false,
            reason: Some("trusted peer key changed; remove and pair again".into()),
        });
    }
    let trusted = TrustedPeer {
        instance_id: peer,
        name: peer_name,
        fingerprint: crypto::fingerprint(&remote_static),
        public_key: remote_static,
        paired_at: unix_secs(),
    };
    inner.lock().trust_peer(trusted)?;
    Ok(PairOutcome {
        trusted: true,
        reason: None,
    })
}

fn configure(stream: &TcpStream) -> Result<(), ClipError> {
    // 握手全程用阻塞读写 + 超时；显式置回阻塞，避免 Windows 把 accept 继承来的
    // 非阻塞模式带进配对（表现为 io: ... 10035 WSAEWOULDBLOCK）。
    stream.set_nonblocking(false)?;
    stream.set_nodelay(true)?;
    stream.set_read_timeout(Some(IO_TIMEOUT))?;
    stream.set_write_timeout(Some(IO_TIMEOUT))?;
    Ok(())
}

fn exchange_info<S: Read + Write>(
    stream: &mut S,
    transport: &mut snow::TransportState,
    own: InstanceId,
    device_name: &str,
    expected: InstanceId,
) -> Result<String, ClipError> {
    send_wire(
        stream,
        transport,
        &Wire::PairInfo {
            protocol: PROTOCOL_VERSION,
            instance_id: own,
            name: device_name.to_owned(),
        },
    )?;
    match read_wire(stream, transport)? {
        Wire::PairInfo {
            protocol,
            instance_id,
            name,
        } => {
            if protocol != PROTOCOL_VERSION || instance_id != expected {
                return Err(ClipError::invalid("pairing identity mismatch"));
            }
            if name.len() > MAX_NAME_BYTES {
                return Err(ClipError::invalid("peer name too long"));
            }
            Ok(name)
        }
        _ => Err(ClipError::invalid("unexpected pairing message")),
    }
}

fn read_decision<S: Read + Write>(
    stream: &mut S,
    transport: &mut snow::TransportState,
) -> Result<bool, ClipError> {
    match read_wire(stream, transport)? {
        Wire::PairDecision { accept } => Ok(accept),
        _ => Err(ClipError::invalid("missing pairing decision")),
    }
}

fn send_wire<S: Write>(
    stream: &mut S,
    transport: &mut snow::TransportState,
    message: &Wire,
) -> Result<(), ClipError> {
    let bytes = wire::encode(message)?;
    noise::send_encrypted(stream, transport, &bytes)
}

fn read_wire<S: Read>(
    stream: &mut S,
    transport: &mut snow::TransportState,
) -> Result<Wire, ClipError> {
    let frame = read_frame_blocking(stream).map_err(ClipError::from)?;
    let plaintext = noise::decrypt(transport, &frame)?;
    wire::decode(&plaintext)
}

/// 等待用户确认。`stop()`/超时/通道关闭都按拒绝处理，绝不默认接受。
fn prompt(
    inner: &Arc<NodeInner>,
    peer: InstanceId,
    name: &str,
    code: &str,
    incoming: bool,
    allow_auto: bool,
    source: IpAddr,
) -> Result<bool, ClipError> {
    // 只有显式开启 auto_connect 且对端已在发现表、指纹一致并通告 CAP_AUTO_PAIR
    // 时才跳过 SAS 确认；否则一律走手动 6 位 SAS 确认。
    if allow_auto {
        return Ok(true);
    }
    let (sender, receiver) = mpsc::sync_channel(1);
    {
        let mut core = inner.lock();
        let now = Instant::now();
        if core
            .pair_prompt_rate
            .get(&source)
            .is_some_and(|last| now.duration_since(*last) < Duration::from_secs(3))
        {
            return Err(ClipError::Busy("pairing prompt rate limited".into()));
        }
        if core.pairing.contains_key(&peer) {
            return Err(ClipError::Busy("pairing prompt already active".into()));
        }
        core.pair_prompt_rate.insert(source, now);
        core.pairing.insert(peer, sender);
        core.push_event(ClipEvent::PairingPrompt {
            instance_id: peer,
            name: name.to_owned(),
            sas: code.to_owned(),
            incoming,
        });
    }
    let deadline = Instant::now() + PAIRING_TIMEOUT;
    let accepted = loop {
        if inner.is_stopped() || Instant::now() >= deadline {
            break false;
        }
        match receiver.recv_timeout(Duration::from_millis(200)) {
            Ok(accept) => break accept,
            Err(RecvTimeoutError::Timeout) => {}
            Err(RecvTimeoutError::Disconnected) => break false,
        }
    };
    inner.lock().pairing.remove(&peer);
    Ok(accepted)
}
