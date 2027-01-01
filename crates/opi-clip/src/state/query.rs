// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! 对端快照与 pending 查询（从 state.rs 拆出守 500 行）。

use super::*;

impl Core {
    pub(crate) fn peer_snapshot(&self) -> Vec<PeerInfo> {
        let mut peers: Vec<PeerInfo> = self
            .discovered
            .iter()
            .map(|(id, peer)| {
                self.peer_info_for(*id, peer.addr, peer.fingerprint, peer.capabilities)
            })
            .collect();
        for (id, session) in &self.sessions {
            if !self.discovered.contains_key(id) {
                let fingerprint = self
                    .trust
                    .get(*id)
                    .map_or(Fingerprint::from_bytes([0; 8]), |peer| peer.fingerprint);
                peers.push(self.peer_info_for(*id, session.addr, fingerprint, 0));
            }
        }
        peers.sort_by_key(|peer| peer.instance_id);
        peers
    }

    pub(super) fn peer_info_for(
        &self,
        id: InstanceId,
        addr: SocketAddr,
        fingerprint: Fingerprint,
        capabilities: u8,
    ) -> PeerInfo {
        let trusted = self.trust.get(id);
        PeerInfo {
            instance_id: id,
            name: trusted.map_or_else(String::new, |peer| peer.name.clone()),
            address: addr,
            fingerprint,
            capabilities,
            trusted: trusted.is_some(),
            connected: self.sessions.contains_key(&id),
        }
    }

    pub(crate) fn pending_for_session(&self, peer: InstanceId) -> Option<StoredEvent> {
        self.pending_local
            .as_ref()
            .filter(|pending| self.current == Some(pending.version))
            .filter(|_| {
                self.pending_local_target
                    .is_none_or(|target| target == peer)
            })
            .cloned()
    }
}
