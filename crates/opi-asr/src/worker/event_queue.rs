// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! Worker 事件队列：有界 VecDeque + 条件变量（`wait_event` 事件入队即唤醒）。

use super::AsrEvent;
use std::collections::VecDeque;
use std::sync::{Arc, Condvar, Mutex, MutexGuard};
use std::time::{Duration, Instant};

const MAX_QUEUED_EVENTS: usize = 1024;

pub(super) type Events = Arc<EventQueue>;

pub(super) struct EventQueue {
    items: Mutex<VecDeque<AsrEvent>>,
    ready: Condvar,
}

fn lock<T>(m: &Mutex<T>) -> MutexGuard<'_, T> {
    m.lock().unwrap_or_else(|poison| poison.into_inner())
}

impl EventQueue {
    pub(super) fn new() -> Self {
        Self {
            items: Mutex::new(VecDeque::new()),
            ready: Condvar::new(),
        }
    }

    pub(super) fn clear(&self) {
        lock(&self.items).clear();
        self.ready.notify_all();
    }

    pub(super) fn pop_front(&self) -> Option<AsrEvent> {
        lock(&self.items).pop_front()
    }

    pub(super) fn push_front(&self, event: AsrEvent) {
        lock(&self.items).push_front(event);
        self.ready.notify_all();
    }

    pub(super) fn push_back_capped(&self, event: AsrEvent) {
        let mut queue = lock(&self.items);
        if queue.len() >= MAX_QUEUED_EVENTS {
            queue.pop_front();
        }
        queue.push_back(event);
        drop(queue);
        self.ready.notify_all();
    }

    pub(super) fn wait_front(&self, timeout: Duration) -> Option<AsrEvent> {
        let mut queue = lock(&self.items);
        if let Some(event) = queue.pop_front() {
            return Some(event);
        }
        if timeout.is_zero() {
            return None;
        }
        let deadline = Instant::now() + timeout;
        loop {
            let left = deadline.saturating_duration_since(Instant::now());
            if left.is_zero() {
                return None;
            }
            let (guard, wait) = self
                .ready
                .wait_timeout(queue, left)
                .unwrap_or_else(|poison| poison.into_inner());
            queue = guard;
            if let Some(event) = queue.pop_front() {
                return Some(event);
            }
            if wait.timed_out() {
                return None;
            }
        }
    }
}

/// 测试直接检查队列内容。
#[cfg(test)]
pub(super) fn queued_events(events: &EventQueue) -> Vec<AsrEvent> {
    lock(&events.items).iter().cloned().collect()
}
