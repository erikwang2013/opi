// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 公开句柄与线程编排。停止语义：置位 → 清空内存队列（会话发送端同时 drop）→
//! join 主线程 → 最多等 1 秒让会话/配对线程自行退出。没有剪贴板历史可清。

mod transfers;

use crate::ClipError;
use crate::config::ClipConfig;
use crate::discovery;
use crate::identity::Identity;
use crate::net;
use crate::pairing;
use crate::state::{Backoff, Core, Routes};
use crate::trust::TrustStore;
use crate::types::{
    ClipEvent, Fingerprint, InstanceId, Outbound, PeerInfo, PublishOutcome, SessionEntry,
    StoredEvent,
};
use std::collections::HashMap;
use std::io;
use std::net::{IpAddr, Ipv4Addr, SocketAddr, TcpListener};
use std::sync::atomic::{AtomicBool, AtomicU64, AtomicUsize, Ordering};
use std::sync::{Arc, Mutex, MutexGuard};
use std::thread::{self, JoinHandle};
use std::time::{Duration, Instant};

const MAX_ACTIVE: usize = 32;
const MAX_ACTIVE_PER_IP: usize = 8;
const MAX_BACKOFF_SECS: u64 = 30;
const STABLE_SESSION: Duration = Duration::from_secs(10);

pub(crate) struct NodeInner {
    pub(crate) core: Mutex<Core>,
    pub(crate) stop: AtomicBool,
    pub(crate) identity: Identity,
    pub(crate) config: ClipConfig,
    pub(crate) generation: AtomicU64,
    active: AtomicUsize,
    active_ips: Mutex<HashMap<IpAddr, usize>>,
    /// 诊断计数：只用于设置页显示「发/收过多少发现报文」，不含内容。
    pub(crate) beacons_sent: AtomicU64,
    pub(crate) beacons_received: AtomicU64,
    /// 手动连接：设置页输入的对方 IPv4，由发现线程取走发送探测。
    pub(crate) probes: Mutex<Vec<Ipv4Addr>>,
}

impl NodeInner {
    pub(crate) fn lock(&self) -> MutexGuard<'_, Core> {
        self.core
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner)
    }

    pub(crate) fn is_stopped(&self) -> bool {
        self.stop.load(Ordering::SeqCst)
    }

    pub(crate) fn emit(&self, event: ClipEvent) {
        let mut core = self.lock();
        // 停止标志必须在锁内复查：否则 stop() 清空队列后，已通过首检的线程
        // 仍可能把事件插回队列。
        if !self.is_stopped() {
            core.push_event(event);
        }
    }

    pub(crate) fn push_error(&self, message: impl Into<String>) {
        self.emit(ClipEvent::Error {
            message: message.into(),
        });
    }

    /// 注册会话；双方同时发起时按「发起方 ID 较大者胜出」保留同一条连接，
    /// 否则两边可能各留一条对端已关闭的半连接。
    pub(crate) fn register_session(
        &self,
        peer: InstanceId,
        addr: SocketAddr,
        tx: std::sync::mpsc::SyncSender<Outbound>,
        initiator: InstanceId,
    ) -> Option<(u64, Option<StoredEvent>)> {
        let own = self.identity.instance_id;
        let responder = if initiator == own { peer } else { own };
        let preferred = initiator > responder;
        let generation = self.generation.fetch_add(1, Ordering::SeqCst) + 1;
        let mut core = self.lock();
        if let Some(existing) = core.sessions.get(&peer) {
            if existing.preferred || !preferred {
                return None;
            }
            core.sessions.remove(&peer);
        }
        core.sessions.insert(
            peer,
            SessionEntry {
                tx,
                generation,
                addr,
                preferred,
            },
        );
        core.connecting.remove(&peer);
        core.retry_outbound.remove(&peer);
        // 连接成功即清掉失败计数：否则启动期的几次抖动会把 attempts 抬高，
        // 刚连上就掉线（重装/清数据）时要等 16/32 秒才重配。真短命会话掉线后
        // unregister_session 会从 0 重新计到 1，仍有 2 秒退避，不会热循环。
        core.backoff.remove(&peer);
        Some((generation, core.pending_for_session(peer)))
    }

    pub(crate) fn unregister_session(&self, peer: InstanceId, generation: u64, started: Instant) {
        let mut core = self.lock();
        let removed = core
            .sessions
            .get(&peer)
            .is_some_and(|session| session.generation == generation);
        if removed {
            core.sessions.remove(&peer);
            core.retry_outbound.remove(&peer);
            core.connecting.remove(&peer);
        }
        if removed && !self.is_stopped() {
            let attempts = if started.elapsed() >= STABLE_SESSION {
                0
            } else {
                core.backoff
                    .get(&peer)
                    .map_or(0, |b| b.attempts)
                    .saturating_add(1)
            };
            core.backoff.insert(
                peer,
                Backoff {
                    attempts,
                    next: Instant::now() + backoff_delay(attempts),
                },
            );
        }
    }

    /// 取回队列满时暂存的待发事件（只给仍存活的那个会话代次）。
    pub(crate) fn take_retry(&self, peer: InstanceId, generation: u64) -> Option<StoredEvent> {
        let mut core = self.lock();
        let active = core
            .sessions
            .get(&peer)
            .is_some_and(|entry| entry.generation == generation);
        if !active {
            return None;
        }
        core.retry_outbound.remove(&peer)
    }

    pub(crate) fn schedule_backoff(&self, peer: InstanceId) {
        let mut core = self.lock();
        core.connecting.remove(&peer);
        if self.is_stopped() {
            return;
        }
        let attempts = core
            .backoff
            .get(&peer)
            .map_or(0, |b| b.attempts)
            .saturating_add(1);
        core.backoff.insert(
            peer,
            Backoff {
                attempts,
                next: Instant::now() + backoff_delay(attempts),
            },
        );
    }
}

fn backoff_delay(attempts: u32) -> Duration {
    Duration::from_secs((1u64 << attempts.min(5)).min(MAX_BACKOFF_SECS))
}

pub struct ClipNode {
    inner: Arc<NodeInner>,
    threads: Mutex<Vec<JoinHandle<()>>>,
}

impl ClipNode {
    pub fn start(config: ClipConfig) -> Result<Self, ClipError> {
        config.validate()?;
        std::fs::create_dir_all(&config.data_dir)?;
        let identity = Identity::load_or_create(&config.data_dir)?;
        let trust_path = config.data_dir.join("trust.json");
        let trust = TrustStore::load(&trust_path)?;

        let listener = TcpListener::bind((Ipv4Addr::UNSPECIFIED, config.tcp_port))?;
        listener.set_nonblocking(true)?;
        let tcp_port = listener.local_addr()?.port();
        let udp = discovery::bind(config.discovery_port, config.advertise_ipv4)?;

        let inner = Arc::new(NodeInner {
            core: Mutex::new(Core::new(
                identity.instance_id,
                identity.public_key.clone(),
                trust,
                trust_path,
            )),
            stop: AtomicBool::new(false),
            identity,
            config,
            generation: AtomicU64::new(0),
            active: AtomicUsize::new(0),
            active_ips: Mutex::new(HashMap::new()),
            beacons_sent: AtomicU64::new(0),
            beacons_received: AtomicU64::new(0),
            probes: Mutex::new(Vec::new()),
        });

        let mut threads = Vec::new();
        let spawned = (|| -> io::Result<()> {
            let discovery_inner = inner.clone();
            threads.push(spawn_named("opi-clip-discovery", move || {
                net::discovery_loop(discovery_inner, udp, tcp_port);
            })?);
            let accept_inner = inner.clone();
            threads.push(spawn_named("opi-clip-accept", move || {
                net::accept_loop(accept_inner, listener);
            })?);
            let supervisor_inner = inner.clone();
            threads.push(spawn_named("opi-clip-supervisor", move || {
                net::supervisor_loop(supervisor_inner);
            })?);
            Ok(())
        })();
        if let Err(error) = spawned {
            inner.stop.store(true, Ordering::SeqCst);
            for handle in threads {
                let _ = handle.join();
            }
            return Err(error.into());
        }
        Ok(Self {
            inner,
            threads: Mutex::new(threads),
        })
    }

    pub fn local_instance_id(&self) -> InstanceId {
        self.inner.identity.instance_id
    }

    pub fn local_fingerprint(&self) -> Fingerprint {
        self.inner.identity.fingerprint
    }

    pub fn config(&self) -> &ClipConfig {
        &self.inner.config
    }

    /// 本地剪贴板变化。无连接时事件保留在内存 pending 中，等会话建立后补发。
    pub fn publish_text(&self, text: &str) -> Result<PublishOutcome, ClipError> {
        if self.inner.is_stopped() {
            return Err(ClipError::Stopped);
        }
        let (event, senders) = {
            let mut core = self.inner.lock();
            let Some(event) = core.prepare_local(text)? else {
                return Ok(PublishOutcome::SuppressedLoop);
            };
            // 会话建立时已验过 Noise_KK 静态公钥，这里再按信任表过滤一次：
            // 自动剪贴板只允许发给已配对/已信任设备（文件传输同一条门槛）。
            let senders: Vec<_> = core
                .sessions
                .iter()
                .filter(|(peer, _)| core.trust.contains(**peer))
                .filter(|(peer, _)| core.routes.send.is_none_or(|target| target == **peer))
                .map(|(peer, session)| (*peer, session.tx.clone()))
                .collect();
            (event, senders)
        };
        let mut peers = 0;
        let mut full = Vec::new();
        for (peer, sender) in senders {
            match sender.try_send(Outbound::Publish(event.clone())) {
                Ok(()) => peers += 1,
                Err(std::sync::mpsc::TrySendError::Full(_)) => full.push(peer),
                Err(std::sync::mpsc::TrySendError::Disconnected(_)) => {}
            }
        }
        if !full.is_empty() {
            let mut core = self.inner.lock();
            for peer in full {
                if core.sessions.contains_key(&peer) {
                    core.retry_outbound.insert(peer, event.clone());
                    peers += 1;
                }
            }
        }
        Ok(PublishOutcome::Published {
            event_id: event.event_id,
            version: event.version,
            peers,
        })
    }

    /// 文本/剪贴板路由：`None` = 全部已配对设备。发送侧只影响已建立的会话；
    /// 接收侧在内核落事件前过滤（只 ACK，不写远端哈希/事件队列）。
    pub fn set_text_routes(&self, send: Option<InstanceId>, receive: Option<InstanceId>) {
        self.inner.lock().routes = Routes { send, receive };
    }

    pub fn poll_event(&self) -> Option<ClipEvent> {
        self.inner.lock().events.pop_front()
    }

    pub fn peers(&self) -> Vec<PeerInfo> {
        self.inner.lock().peer_snapshot()
    }

    /// 手动探测一个 IPv4：对端收到后单播回复，随后出现在 peers 里。
    pub fn probe(&self, ip: Ipv4Addr) -> Result<(), ClipError> {
        if self.inner.is_stopped() {
            return Err(ClipError::Stopped);
        }
        self.inner
            .probes
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner)
            .push(ip);
        Ok(())
    }

    /// `(beacons_sent, beacons_received)`：发现链路诊断，不含剪贴板内容。
    pub fn discovery_stats(&self) -> (u64, u64) {
        (
            self.inner.beacons_sent.load(Ordering::Relaxed),
            self.inner.beacons_received.load(Ordering::Relaxed),
        )
    }

    /// 对发现到的未知实例发起 Noise_XX 配对；SAS 通过 `PairingPrompt` 事件返回。
    pub fn pair(&self, peer: InstanceId) -> Result<(), ClipError> {
        if self.inner.is_stopped() {
            return Err(ClipError::Stopped);
        }
        let addr = {
            let mut core = self.inner.lock();
            if core.trust.contains(peer) {
                return Err(ClipError::Busy("peer is already trusted".into()));
            }
            let Some(discovered) = core.discovered.get(&peer) else {
                return Err(ClipError::PeerNotFound);
            };
            let addr = discovered.addr;
            if !core.pairing_attempts.insert(peer) {
                return Err(ClipError::Busy("pairing already in progress".into()));
            }
            addr
        };

        let Some(guard) = ActiveGuard::enter(&self.inner, None) else {
            self.inner.lock().pairing_attempts.remove(&peer);
            return Err(ClipError::Busy("too many active connections".into()));
        };
        let inner = self.inner.clone();
        let spawned = spawn_named("opi-clip-pair-init", move || {
            let _guard = guard;
            pairing::run_initiator(inner, peer, addr);
        });
        if let Err(error) = spawned {
            self.inner.lock().pairing_attempts.remove(&peer);
            return Err(error.into());
        }
        Ok(())
    }

    /// 用户在 SAS 界面上确认/拒绝。必须在收到 `PairingPrompt` 后调用一次。
    pub fn confirm_pairing(&self, peer: InstanceId, accept: bool) -> Result<(), ClipError> {
        let sender = self
            .inner
            .lock()
            .pairing
            .remove(&peer)
            .ok_or(ClipError::NotPairing)?;
        sender.try_send(accept).map_err(|_| ClipError::NotPairing)
    }

    pub fn set_pairing_enabled(&self, enabled: bool) {
        self.inner.lock().pairing_enabled = enabled;
    }

    pub fn forget_peer(&self, peer: InstanceId) -> Result<(), ClipError> {
        let mut core = self.inner.lock();
        core.forget_peer(peer)?;
        core.discovered.remove(&peer);
        core.sessions.remove(&peer);
        core.pairing.remove(&peer);
        core.connecting.remove(&peer);
        core.backoff.remove(&peer);
        core.pairing_attempts.remove(&peer);
        Ok(())
    }

    pub fn stop(&self) {
        if self.inner.stop.swap(true, Ordering::SeqCst) {
            return;
        }
        self.inner.lock().mark_stopped();
        let handles = {
            let mut guard = self
                .threads
                .lock()
                .unwrap_or_else(std::sync::PoisonError::into_inner);
            std::mem::take(&mut *guard)
        };
        for handle in handles {
            let _ = handle.join();
        }
        let deadline = Instant::now() + Duration::from_secs(1);
        while self.inner.active.load(Ordering::SeqCst) > 0 && Instant::now() < deadline {
            thread::sleep(Duration::from_millis(10));
        }
    }
}

impl Drop for ClipNode {
    fn drop(&mut self) {
        self.stop();
    }
}

pub(crate) struct ActiveGuard {
    inner: Arc<NodeInner>,
    ip: Option<IpAddr>,
}

impl ActiveGuard {
    pub(crate) fn enter(inner: &Arc<NodeInner>, ip: Option<IpAddr>) -> Option<Self> {
        if let Some(ip) = ip {
            let mut map = inner
                .active_ips
                .lock()
                .unwrap_or_else(std::sync::PoisonError::into_inner);
            let count = map.get(&ip).copied().unwrap_or(0);
            if count >= MAX_ACTIVE_PER_IP {
                return None;
            }
            map.insert(ip, count + 1);
        }
        if inner.active.fetch_add(1, Ordering::SeqCst) >= MAX_ACTIVE {
            inner.active.fetch_sub(1, Ordering::SeqCst);
            if let Some(ip) = ip {
                let mut map = inner
                    .active_ips
                    .lock()
                    .unwrap_or_else(std::sync::PoisonError::into_inner);
                if let Some(count) = map.get_mut(&ip) {
                    *count = count.saturating_sub(1);
                    if *count == 0 {
                        map.remove(&ip);
                    }
                }
            }
            return None;
        }
        Some(Self {
            inner: inner.clone(),
            ip,
        })
    }
}

impl Drop for ActiveGuard {
    fn drop(&mut self) {
        self.inner.active.fetch_sub(1, Ordering::SeqCst);
        if let Some(ip) = self.ip {
            let mut map = self
                .inner
                .active_ips
                .lock()
                .unwrap_or_else(std::sync::PoisonError::into_inner);
            if let Some(count) = map.get_mut(&ip) {
                *count = count.saturating_sub(1);
                if *count == 0 {
                    map.remove(&ip);
                }
            }
        }
    }
}

pub(crate) fn spawn_named<F>(name: &str, work: F) -> io::Result<JoinHandle<()>>
where
    F: FnOnce() + Send + 'static,
{
    thread::Builder::new().name(name.to_owned()).spawn(work)
}
