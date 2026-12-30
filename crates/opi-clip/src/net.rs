// SPDX-FileCopyrightText: 2026 erik.xyz
// SPDX-License-Identifier: MIT

//! 网络线程与连接处理：发现、accept、监督重连、会话/配对握手分派。
//! 会话线程由 `session` 模块在握手完成后接管。

use crate::ClipError;
use crate::crypto;
use crate::discovery::{self, Beacon};
use crate::frame::{LinkHeader, LinkMode, read_frame_blocking, write_frame};
use crate::node::{ActiveGuard, NodeInner, spawn_named};
use crate::noise;
use crate::pairing;
use crate::session;
use crate::types::{BEACON_INTERVAL, CAP_AUTO_PAIR, InstanceId};
use std::io::{self, Read, Write};
use std::net::{SocketAddr, TcpListener, TcpStream, UdpSocket};
use std::sync::Arc;
use std::thread;
use std::time::{Duration, Instant};

const CONNECT_TIMEOUT: Duration = Duration::from_secs(3);
const HANDSHAKE_TIMEOUT: Duration = Duration::from_secs(3);
const SUPERVISOR_TICK: Duration = Duration::from_millis(100);
/// 没有发现已信任设备时，每隔这么久对 /24 逐机发一次探测；一旦发现就停。
/// /24 探测每次 254 个 sendto，在 ARP 未解析的网段上可能阻塞数秒，因此放到独立
/// 线程发送，发现线程继续收包读组播；8 秒与注释里的兜底周期一致。
const PROBE_INTERVAL: Duration = Duration::from_secs(8);
const PROBE_FIRST_DELAY: Duration = Duration::ZERO;

/// 握手/首帧阶段的 TcpStream 包装：所有读写受绝对截止时间约束。
/// 防止对端每 <超时 时间滴一个字节把 32 个连接槽长期占住（慢速连接 DoS）。
pub(crate) struct TimedStream {
    inner: TcpStream,
    deadline: Option<Instant>,
    idle_timeout: Duration,
}

impl TimedStream {
    pub(crate) fn new(inner: TcpStream, deadline: Instant) -> Self {
        let _ = inner.set_nonblocking(false);
        let _ = inner.set_nodelay(true);
        Self {
            inner,
            deadline: Some(deadline),
            idle_timeout: HANDSHAKE_TIMEOUT,
        }
    }

    /// 握手完成后解除总截止时间，改用正常单次读写超时（例如等待用户确认 SAS）。
    pub(crate) fn clear_deadline(&mut self, timeout: Duration) {
        self.deadline = None;
        self.idle_timeout = timeout;
    }

    pub(crate) fn into_inner(self) -> TcpStream {
        self.inner
    }

    fn arm(&self) -> io::Result<()> {
        let timeout = if let Some(deadline) = self.deadline {
            let now = Instant::now();
            if now >= deadline {
                return Err(io::Error::new(
                    io::ErrorKind::TimedOut,
                    "handshake deadline",
                ));
            }
            deadline - now
        } else {
            self.idle_timeout
        };
        self.inner.set_read_timeout(Some(timeout))?;
        self.inner.set_write_timeout(Some(timeout))?;
        Ok(())
    }
}

impl Read for TimedStream {
    fn read(&mut self, buf: &mut [u8]) -> io::Result<usize> {
        self.arm()?;
        self.inner.read(buf)
    }
}

impl Write for TimedStream {
    fn write(&mut self, buf: &[u8]) -> io::Result<usize> {
        self.arm()?;
        self.inner.write(buf)
    }

    fn flush(&mut self) -> io::Result<()> {
        self.inner.flush()
    }
}

/// 当前 beacon 的能力位：配置打开自动连接时额外通告 CAP_AUTO_PAIR。
fn make_beacon(inner: &NodeInner, tcp_port: u16) -> Beacon {
    let core = inner.lock();
    let mut capabilities = core.capabilities();
    if inner.config.auto_connect {
        capabilities |= CAP_AUTO_PAIR;
    }
    discovery::beacon_for(core.instance_id, &core.public_key, tcp_port, capabilities)
}

/// UDP 上由 ICMP 反馈来的错误不是套接字坏了：Windows 对发往无监听端口的主机
/// 会把 port-unreachable 作为 WSAECONNRESET（10054，ConnectionReset）报给下一次
/// `recv_from`。发现线程刚启动就会对 /24 发 254 个探测，于是第一次 recv 就可能
/// 收到它；若按致命错误退出，Windows 端会永久丢失发现能力（表现正是「无法自动
/// 配对」）。这些错误继续收包即可。
fn is_transient_recv_error(kind: io::ErrorKind) -> bool {
    matches!(
        kind,
        io::ErrorKind::WouldBlock
            | io::ErrorKind::TimedOut
            | io::ErrorKind::Interrupted
            | io::ErrorKind::ConnectionReset
            | io::ErrorKind::ConnectionRefused
            | io::ErrorKind::ConnectionAborted
            | io::ErrorKind::HostUnreachable
            | io::ErrorKind::NetworkUnreachable
    )
}

pub(crate) fn discovery_loop(inner: Arc<NodeInner>, socket: UdpSocket, tcp_port: u16) {
    let mut next_beacon = Instant::now();
    let mut next_probe = Instant::now() + PROBE_FIRST_DELAY;
    let mut buffer = [0u8; 64];
    while !inner.is_stopped() {
        let now = Instant::now();
        let beacon = if now >= next_beacon || now >= next_probe {
            Some(make_beacon(&inner, tcp_port))
        } else {
            None
        };
        if now >= next_beacon {
            if let Some(beacon) = beacon {
                let _ = discovery::send_beacon(
                    &socket,
                    inner.config.discovery_port,
                    beacon,
                    inner.config.advertise_ipv4,
                    inner.config.advertise_prefix,
                );
                inner
                    .beacons_sent
                    .fetch_add(1, std::sync::atomic::Ordering::Relaxed);
            }
            next_beacon = now + BEACON_INTERVAL;
        }
        if now >= next_probe {
            // 发现表被未认证信标灌满时仍要探测：只要没有已信任的已发现设备就继续。
            let no_trusted = {
                let core = inner.lock();
                !core.discovered.keys().any(|id| core.trust.contains(*id))
            };
            if no_trusted
                && let Some(beacon) = beacon
                && let Ok(probe_socket) = socket.try_clone()
            {
                // /24 探测在 ARP 未解析的网段上可能阻塞数秒：放到独立线程发，
                // 发现线程继续收包，新设备上线时的 beacon 不会被探测卡住（一对多自动配对更稳）。
                let probe_inner = inner.clone();
                let _ = spawn_named("opi-clip-probe", move || {
                    let _ = discovery::send_probes(
                        &probe_socket,
                        probe_inner.config.discovery_port,
                        beacon,
                        probe_inner.config.advertise_ipv4,
                        probe_inner.config.advertise_prefix,
                    );
                    probe_inner
                        .beacons_sent
                        .fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                });
            }
            next_probe = now + PROBE_INTERVAL;
        }
        // 手动连接：设置页输入的 IP 立即发一个探测，不等 8 秒周期。
        let requested: Vec<std::net::Ipv4Addr> = {
            let mut q = inner
                .probes
                .lock()
                .unwrap_or_else(std::sync::PoisonError::into_inner);
            std::mem::take(&mut *q)
        };
        if !requested.is_empty() {
            let probe = make_beacon(&inner, tcp_port);
            for ip in requested {
                let _ = discovery::send_probe_to(&socket, inner.config.discovery_port, probe, ip);
                inner
                    .beacons_sent
                    .fetch_add(1, std::sync::atomic::Ordering::Relaxed);
            }
        }
        match socket.recv_from(&mut buffer) {
            Ok((len, source)) => {
                if let Some(mut beacon) = Beacon::decode(&buffer[..len]) {
                    inner
                        .beacons_received
                        .fetch_add(1, std::sync::atomic::Ordering::Relaxed);
                    // /24 探测的报文：立刻单播回一个普通 beacon，让对方也能发现我们。
                    if beacon.capabilities & crate::types::CAP_PROBE != 0 {
                        beacon.capabilities &= !crate::types::CAP_PROBE;
                        let reply = make_beacon(&inner, tcp_port);
                        let _ = socket.send_to(&reply.encode(), source);
                    }
                    inner.lock().observe_beacon(source, beacon, Instant::now());
                }
            }
            Err(error) if is_transient_recv_error(error.kind()) => {}
            Err(error) => {
                inner.push_error(format!("discovery receive: {error}"));
                break;
            }
        }
    }
}

pub(crate) fn accept_loop(inner: Arc<NodeInner>, listener: TcpListener) {
    while !inner.is_stopped() {
        match listener.accept() {
            Ok((stream, source)) => {
                let Some(guard) = ActiveGuard::enter(&inner, Some(source.ip())) else {
                    drop(stream);
                    continue;
                };
                let connection_inner = inner.clone();
                let spawned = spawn_named("opi-clip-conn", move || {
                    let _guard = guard;
                    handle_connection(connection_inner, stream, source);
                });
                if spawned.is_err() {
                    // 线程创建失败时闭包（含 guard）已 drop，不会泄漏计数。
                    continue;
                }
            }
            Err(error) if error.kind() == io::ErrorKind::WouldBlock => {
                thread::sleep(Duration::from_millis(20));
            }
            Err(error) if error.kind() == io::ErrorKind::Interrupted => {}
            Err(error) => {
                inner.push_error(format!("tcp accept: {error}"));
                thread::sleep(Duration::from_millis(100));
            }
        }
    }
}

fn handle_connection(inner: Arc<NodeInner>, stream: TcpStream, source: SocketAddr) {
    // Windows 的 accept() 会继承监听套接字的非阻塞模式（Linux 不会）。TimedStream
    // 构造时显式置回阻塞；首帧与握手共用 3 秒绝对截止时间，慢速滴字节会被断开。
    let mut stream = TimedStream::new(stream, Instant::now() + HANDSHAKE_TIMEOUT);

    let header = match read_frame_blocking(&mut stream) {
        Ok(frame) => match LinkHeader::decode(&frame) {
            Ok(header) => header,
            Err(_) => return,
        },
        Err(_) => return,
    };
    if header.responder != inner.identity.instance_id
        || header.initiator == inner.identity.instance_id
    {
        return;
    }

    match header.mode {
        LinkMode::Pairing => handle_pairing_connection(&inner, stream, header, source),
        LinkMode::Session => handle_session_connection(&inner, stream, header, source),
    }
}

fn handle_pairing_connection(
    inner: &Arc<NodeInner>,
    stream: TimedStream,
    header: LinkHeader,
    source: SocketAddr,
) {
    let now = Instant::now();
    {
        let mut core = inner.lock();
        if !core.pairing_enabled
            || core
                .pair_rate
                .get(&(source.ip(), header.initiator))
                .is_some_and(|last| now.duration_since(*last) < Duration::from_secs(3))
            || !core.pairing_attempts.insert(header.initiator)
        {
            return;
        }
        // 已信任也允许重配：两端信任表可能一边有、一边没有（重装/清数据后
        // 常见），或静态公钥变了。拒绝会让「已信任的一侧不发起、未信任的一侧
        // 按 ID 规则不发起」永久卡死。auto_connect 下 SAS 仍是自动接受。
        core.pair_rate.insert((source.ip(), header.initiator), now);
    }
    pairing::run_responder(inner.clone(), stream, header);
}

fn handle_session_connection(
    inner: &Arc<NodeInner>,
    mut stream: TimedStream,
    header: LinkHeader,
    source: SocketAddr,
) {
    let Some(trusted) = inner.lock().trust.get(header.initiator).cloned() else {
        return;
    };
    let prologue = crypto::prologue(1, header.initiator, inner.identity.instance_id);
    let Ok(handshake) =
        noise::kk_responder(&mut stream, &inner.identity, &trusted.public_key, &prologue)
    else {
        return;
    };
    if handshake.remote_static != trusted.public_key {
        return;
    }
    session::start(
        inner.clone(),
        stream.into_inner(),
        header.initiator,
        handshake,
        source,
    );
}

pub(crate) fn supervisor_loop(inner: Arc<NodeInner>) {
    while !inner.is_stopped() {
        thread::sleep(SUPERVISOR_TICK);
        if inner.is_stopped() {
            break;
        }
        let now = Instant::now();
        let (actions, pair_actions) = {
            let mut core = inner.lock();
            core.prune(now);
            let own = core.instance_id;
            let mut actions = Vec::new();
            let mut pair_actions = Vec::new();
            for (peer, discovered) in &core.discovered {
                if !core.trust.contains(*peer) {
                    // 未配对仍只由实例 ID 较大的一侧发起，避免双方同时弹 SAS。
                    if *peer <= own {
                        continue;
                    }
                    // 双方都开启自动连接才 TOFU；老客户端没有 CAP_AUTO_PAIR，保持手动 SAS。
                    if inner.config.auto_connect
                        && core.pairing_enabled
                        && discovered.capabilities & CAP_AUTO_PAIR != 0
                        && !core.pairing_attempts.contains(peer)
                        && !core.pairing.contains_key(peer)
                        && core
                            .backoff
                            .get(peer)
                            .is_none_or(|backoff| now >= backoff.next)
                    {
                        pair_actions.push((*peer, discovered.addr));
                    }
                    continue;
                }
                // 已信任设备允许双向发起：对端可能处于后台/省电而不主动连，
                // 单侧规则会让双方一直停在「已发现、未连接」。register_session
                // 对重复会话有去重，同时建链只会保留先到的一条。
                if core.sessions.contains_key(peer) || core.connecting.contains(peer) {
                    continue;
                }
                // 已信任设备绝不自动重配：自动重配会信任未认证信标给出的新公钥。
                // 对端重装或换钥匙后需要用户在设置里移除设备再手动配对。
                if let Some(backoff) = core.backoff.get(peer)
                    && now < backoff.next
                {
                    continue;
                }
                if let Some(trusted) = core.trust.get(*peer) {
                    actions.push((*peer, discovered.addr, trusted.public_key.clone()));
                    // 单边信任恢复：重装/清数据的一侧可能按 ID 规则不会主动发起点对点配对，
                    // 本端（仍信任对方）在会话连接失败（backoff 已建立）后主动重配一次。
                    if inner.config.auto_connect
                        && discovered.capabilities & CAP_AUTO_PAIR != 0
                        && core
                            .backoff
                            .get(peer)
                            .is_some_and(|backoff| backoff.attempts > 0)
                        && !core.pairing_attempts.contains(peer)
                        && !core.pairing.contains_key(peer)
                    {
                        pair_actions.push((*peer, discovered.addr));
                    }
                }
            }
            for (peer, _, _) in &actions {
                core.connecting.insert(*peer);
            }
            for (peer, _) in &pair_actions {
                core.pairing_attempts.insert(*peer);
            }
            (actions, pair_actions)
        };
        for (peer, addr, public_key) in actions {
            spawn_connector(inner.clone(), peer, addr, public_key);
        }
        for (peer, addr) in pair_actions {
            spawn_auto_pair(inner.clone(), peer, addr);
        }
    }
}

/// 自动配对线程。`pairing_attempts` 已由 supervisor 预占，失败时释放并退避。
fn spawn_auto_pair(inner: Arc<NodeInner>, peer: InstanceId, addr: SocketAddr) {
    let Some(guard) = ActiveGuard::enter(&inner, Some(addr.ip())) else {
        inner.lock().pairing_attempts.remove(&peer);
        inner.schedule_backoff(peer);
        return;
    };
    let connection_inner = inner.clone();
    let spawned = spawn_named("opi-clip-auto-pair", move || {
        let _guard = guard;
        pairing::run_initiator(connection_inner, peer, addr);
    });
    if spawned.is_err() {
        inner.lock().pairing_attempts.remove(&peer);
        inner.schedule_backoff(peer);
    }
}

fn spawn_connector(inner: Arc<NodeInner>, peer: InstanceId, addr: SocketAddr, public_key: Vec<u8>) {
    let Some(guard) = ActiveGuard::enter(&inner, Some(addr.ip())) else {
        inner.schedule_backoff(peer);
        return;
    };
    let connection_inner = inner.clone();
    let spawned = spawn_named("opi-clip-session", move || {
        let _guard = guard;
        connect_session(connection_inner, peer, addr, public_key);
    });
    if spawned.is_err() {
        inner.schedule_backoff(peer);
    }
}

fn connect_session(inner: Arc<NodeInner>, peer: InstanceId, addr: SocketAddr, public_key: Vec<u8>) {
    let result = (|| -> Result<(), ClipError> {
        let mut stream = TcpStream::connect_timeout(&addr, CONNECT_TIMEOUT)?;
        stream.set_nodelay(true)?;
        stream.set_read_timeout(Some(HANDSHAKE_TIMEOUT))?;
        stream.set_write_timeout(Some(HANDSHAKE_TIMEOUT))?;
        let header = LinkHeader {
            mode: LinkMode::Session,
            initiator: inner.identity.instance_id,
            responder: peer,
        };
        write_frame(&mut stream, &header.encode())?;
        let prologue = crypto::prologue(1, inner.identity.instance_id, peer);
        let handshake = noise::kk_initiator(&mut stream, &inner.identity, &public_key, &prologue)?;
        if handshake.remote_static != public_key {
            return Err(ClipError::invalid("peer static key mismatch"));
        }
        session::start(inner.clone(), stream, peer, handshake, addr);
        Ok(())
    })();
    if result.is_err() {
        inner.schedule_backoff(peer);
    }
}

#[cfg(test)]
mod tests {
    use super::is_transient_recv_error;
    use std::io::ErrorKind;

    #[test]
    fn udp_icmp_errors_keep_discovery_alive() {
        // Windows 的 WSAECONNRESET（10054）来自 /24 探测触发的 ICMP port-unreachable。
        for kind in [
            ErrorKind::ConnectionReset,
            ErrorKind::ConnectionRefused,
            ErrorKind::ConnectionAborted,
            ErrorKind::HostUnreachable,
            ErrorKind::NetworkUnreachable,
            ErrorKind::WouldBlock,
            ErrorKind::TimedOut,
            ErrorKind::Interrupted,
        ] {
            assert!(is_transient_recv_error(kind), "{kind:?}");
        }
        assert!(!is_transient_recv_error(ErrorKind::PermissionDenied));
    }
}
