// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 发现表/事件队列的边界（从 state.rs 拆出守 500 行）。

use super::*;

use std::net::SocketAddr;
use std::time::Instant;

use super::Discovered;
use crate::discovery::Beacon;
use crate::types::{BEACON_INTERVAL, ClipEvent};

impl Core {
    pub(crate) fn push_event(&mut self, event: ClipEvent) {
        if self.stopped {
            return;
        }
        if self.events.len() >= MAX_EVENTS {
            // 宁可丢一条过期的发现通知，也不丢剪贴板/配对内容事件。
            if let Some(pos) = self
                .events
                .iter()
                .position(|e| matches!(e, ClipEvent::PeerDiscovered(_)))
            {
                self.events.remove(pos);
            } else {
                self.events.pop_front();
            }
        }
        self.events.push_back(event);
    }

    pub(crate) fn observe_beacon(&mut self, source: SocketAddr, beacon: Beacon, now: Instant) {
        if beacon.instance_id == self.instance_id {
            return;
        }
        // 已信任设备的身份指纹来自信任表，不接受未认证信标换钥匙。
        if let Some(trusted) = self.trust.get(beacon.instance_id)
            && trusted.fingerprint != beacon.fingerprint
        {
            return;
        }
        let addr = Beacon::peer_addr(source, beacon.tcp_port);
        let trusted = self.trust.contains(beacon.instance_id);
        if let Some(old) = self.discovered.get(&beacon.instance_id) {
            // 已信任设备换地址：只有旧地址超过 2 个信标周期没再出现才接受新地址，
            // 防止重放信标把出站连接劫持到攻击者地址。
            if trusted
                && old.addr != addr
                && now.duration_since(old.last_seen) < BEACON_INTERVAL * 2
            {
                return;
            }
        } else if self.discovered.len() >= MAX_DISCOVERED {
            // 表满时淘汰最旧的非信任条目，保留信任设备的位置；全是信任设备才丢弃。
            let oldest = self
                .discovered
                .iter()
                .filter(|(id, _)| !self.trust.contains(**id))
                .min_by_key(|(_, peer)| peer.last_seen)
                .map(|(id, _)| *id);
            match oldest {
                Some(id) => {
                    self.discovered.remove(&id);
                }
                None => return,
            }
        }
        let changed = self.discovered.get(&beacon.instance_id).is_none_or(|old| {
            old.addr != addr
                || old.fingerprint != beacon.fingerprint
                || old.capabilities != beacon.capabilities
        });
        self.discovered.insert(
            beacon.instance_id,
            Discovered {
                addr,
                fingerprint: beacon.fingerprint,
                capabilities: beacon.capabilities,
                last_seen: now,
            },
        );
        if changed {
            let info = self.peer_info_for(
                beacon.instance_id,
                addr,
                beacon.fingerprint,
                beacon.capabilities,
            );
            self.push_event(ClipEvent::PeerDiscovered(info));
        }
    }
}
