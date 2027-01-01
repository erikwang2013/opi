// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

//! opi-clip 事件/状态/控制面快照的纯逻辑门禁（无 FFI、无剪贴板、无网络）。

package xyz.erik.opi.candidate

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Assert.assertTrue
import org.junit.Test

private const val ID = "0123456789abcdef0123456789abcdef"
private const val EID = "fedcba9876543210fedcba9876543210"

class ClipProtocolTest {

    @Test
    fun `parses every event shape the core emits`() {
        val discovered = """{"type":"peer_discovered","peer":{"instance_id":"$ID",
            "name":"书桌","address":"192.168.1.5:4000","fingerprint":"$EID",
            "capabilities":["text"],"trusted":true,"connected":true}}"""
        assertEquals(
            ClipEvent.PeerDiscovered(ClipPeer(ID, "书桌", "192.168.1.5:4000", true, true)),
            parseClipEvent(discovered),
        )

        assertEquals(
            ClipEvent.PeerOffline(ID),
            parseClipEvent("""{"type":"peer_offline","instance_id":"$ID"}"""),
        )
        assertEquals(
            ClipEvent.PairingPrompt(ID, "书桌", "123456", true),
            parseClipEvent(
                """{"type":"pairing_prompt","instance_id":"$ID","name":"书桌","sas":"123456","incoming":true}""",
            ),
        )
        // 成功时 reason 是 JSON null —— 这条专门盯解析器的 null 支持。
        assertEquals(
            ClipEvent.PairingFinished(ID, true, null),
            parseClipEvent(
                """{"type":"pairing_finished","instance_id":"$ID","trusted":true,"reason":null}""",
            ),
        )
        assertEquals(
            ClipEvent.PairingFinished(ID, false, "rejected"),
            parseClipEvent(
                """{"type":"pairing_finished","instance_id":"$ID","trusted":false,
                    "reason":"rejected"}""",
            ),
        )
        assertEquals(
            ClipEvent.ClipboardReceived(ID, "a\nb\"c", EID),
            parseClipEvent(
                """{"type":"clipboard_received","instance_id":"$ID","text":"a\nb\"c",
                    "version":{"wall_ms":1,"counter":2,"instance_id":"$ID",
                    "event_id":"$EID"}}""",
            ),
        )
        assertEquals(
            ClipEvent.SendFailed(ID),
            parseClipEvent("""{"type":"send_failed","instance_id":"$ID","event_id":"$EID"}"""),
        )
        assertEquals(
            ClipEvent.Error("boom"),
            parseClipEvent("""{"type":"error","message":"boom"}"""),
        )
    }

    @Test
    fun `bad or unknown events are dropped`() {
        assertNull(parseClipEvent(""))
        assertNull(parseClipEvent("not json"))
        assertNull(parseClipEvent("""{"type":"future_thing"}"""))
        assertNull(parseClipEvent("""{"type":"peer_offline"}"""))
        assertNull(parseClipEvent("""{"type":"clipboard_received","instance_id":"$ID"}"""))
        // 解析器现在认识 null（不把整份载荷判死）。
        assertEquals(JVal.JNull, parseLine("""{"a":null}""")?.get("a"))
    }

    @Test
    fun `lan picker ignores WSL even when java only exposes eth0 names`() {
        // Windows JDK < 21：name 是 JDK 自造的 eth0/eth1，WSL 只在 displayName 里。
        val picked = pickLanAddress(
            listOf(
                LanCandidate("eth0", "vEthernet (WSL (Hyper-V firewall))", "172.28.0.1", 20),
                LanCandidate("eth1", "Realtek PCIe GbE Family Controller", "192.168.1.20", 24),
            ),
            routeIp = "192.168.1.20",
        )
        assertEquals(LanAddress("eth1", "192.168.1.20", 24), picked)
    }

    @Test
    fun `lan picker uses display name on jdk 21 windows names`() {
        val picked = pickLanAddress(
            listOf(
                LanCandidate("vethernet_32768", "vEthernet (Default Switch)", "172.20.0.1", 20),
                LanCandidate("wireless_32768", "Intel(R) Wi-Fi 6E AX211", "10.0.0.9", 24),
            ),
            routeIp = null,
        )
        assertEquals("10.0.0.9", picked?.ip)
    }

    @Test
    fun `lan picker never prefers wsl even if the route points at it`() {
        val picked = pickLanAddress(
            listOf(
                LanCandidate("eth0", "vEthernet (WSL)", "172.28.0.1", 20, virtual = true),
                LanCandidate("eth1", "Realtek PCIe GbE", "192.168.1.20", 24),
            ),
            routeIp = "172.28.0.1",
        )
        assertEquals("192.168.1.20", picked?.ip)
    }

    @Test
    fun `lan picker skips linux bridge and docker subnets`() {
        val picked = pickLanAddress(
            listOf(
                LanCandidate("veth123", "", "169.254.1.1", 16), // 链路本地：先被过滤
                LanCandidate("br-47ef89938a1b", "", "192.168.0.1", 20),
                LanCandidate("docker0", "", "172.17.0.1", 16),
                LanCandidate("wlp3s0", "", "192.168.31.87", 24),
            ),
            routeIp = "192.168.31.87",
        )
        assertEquals(LanAddress("wlp3s0", "192.168.31.87", 24), picked)
    }

    @Test
    fun `lan picker falls back to a virtual adapter when nothing physical exists`() {
        val picked = pickLanAddress(
            listOf(LanCandidate("eth0", "vEthernet (WSL)", "172.28.0.1", 20)),
            routeIp = null,
        )
        assertEquals("172.28.0.1", picked?.ip)
    }

    @Test
    fun `lan picker rejects non-lan addresses`() {
        assertNull(pickLanAddress(listOf(LanCandidate("eth0", "Ethernet", "8.8.8.8", 24)), null))
        assertNull(pickLanAddress(emptyList(), "192.168.1.2"))
    }

    @Test
    fun `peers array parses and malformed entries are skipped`() {
        val peers = parseClipPeers(
            """[{"instance_id":"$ID","name":"A","address":"1.2.3.4:5",
                "trusted":false,"connected":true},{"name":"bad"}]""",
        )
        assertEquals(listOf(ClipPeer(ID, "A", "1.2.3.4:5", false, true)), peers)
        assertTrue(parseClipPeers("[]").isEmpty())
        assertTrue(parseClipPeers("not-json").isEmpty())
        assertTrue(parseClipPeers("").isEmpty())
    }

    @Test
    fun `reducer tracks pending and source but never stores text`() {
        var ui = ClipUiState().applyEvent(
            ClipEvent.PeerDiscovered(ClipPeer(ID, "书桌", "10.0.0.2:1", true, true)),
        )
        ui = ui.applyEvent(ClipEvent.PairingPrompt(ID, "书桌", "123456", true))
        assertEquals(ClipPending(ID, "书桌", "123456", true), ui.pending[ID])

        ui = ui.applyEvent(ClipEvent.PairingFinished(ID, false, "rejected"))
        assertNull(ui.pending[ID])
        assertEquals("Pairing with device 书桌 did not complete: rejected", ui.lastError)

        val received = ui.applyEvent(ClipEvent.ClipboardReceived(ID, "TOP-SECRET", EID))
        assertEquals("书桌", received.lastSource)
        assertFalse(received.toString().contains("TOP-SECRET"))
        // 同一 event_id 重复投递：状态不变（UI 不会重复提示/重复写剪贴板）。
        assertSame(received, received.applyEvent(ClipEvent.ClipboardReceived(ID, "OTHER", EID)))

        val second = received.applyEvent(ClipEvent.ClipboardReceived(ID, "OTHER", EID + "a"))
        assertEquals("书桌", second.lastSource)
        assertFalse(second.toString().contains("OTHER"))

        val failed = second.applyEvent(ClipEvent.SendFailed(ID))
        assertEquals("Sending to 书桌 failed", failed.lastError)
        val longError = failed.applyEvent(ClipEvent.Error("x".repeat(400)))
        assertEquals(300, longError.lastError?.length)
        assertNull(failed.applyEvent(ClipEvent.PairingFinished(ID, true, null)).lastError)
    }

    @Test
    fun `status snapshot round trips and has no clipboard text field`() {
        val st = ClipStatus(
            enabled = true,
            running = true,
            mode = ClipMode.MANUAL,
            deviceName = "书桌 \"A\"",
            peers = listOf(ClipPeer(ID, "书桌", "10.0.0.2:1", true, true)),
            pending = listOf(ClipPending(ID, "书桌", "654321", false)),
            lastSource = "书桌",
            lastError = null,
            ffiError = null,
        )
        val wire = encodeClipStatus(st)
        assertEquals(st, parseClipStatus(wire))
        assertTrue(wire.contains("\"last_error\":null"))
        assertNull(parseClipStatus("not json"))
        assertNull(parseClipStatus("""{"ok":false}"""))
    }

    @Test
    fun `mode degrades to manual only on wayland`() {
        assertEquals(ClipMode.POLL, clipModeFor(windows = true, sessionType = "wayland", waylandDisplay = null))
        assertEquals(ClipMode.POLL, clipModeFor(windows = false, sessionType = "x11", waylandDisplay = null))
        assertEquals(ClipMode.POLL, clipModeFor(windows = false, sessionType = null, waylandDisplay = ""))
        assertEquals(ClipMode.MANUAL, clipModeFor(windows = false, sessionType = "wayland", waylandDisplay = null))
        assertEquals(ClipMode.MANUAL, clipModeFor(windows = false, sessionType = "Wayland", waylandDisplay = null))
        assertEquals(ClipMode.MANUAL, clipModeFor(windows = false, sessionType = null, waylandDisplay = "wayland-0"))
    }

    @Test
    fun `device name is non-empty, capped and sanitized to chinese letters digits and dashes`() {
        assertEquals("opidesktop", clipDeviceName(null))
        assertEquals("opidesktop", clipDeviceName("   "))
        assertEquals("a".repeat(64), clipDeviceName("a".repeat(100)))
        // 空格/撇号先清掉；短横线、下划线（半角/全角）保留。
        assertEquals("EriksiPhone", clipDeviceName("Erik's iPhone"))
        assertEquals("DESKTOP-ABC", clipDeviceName("DESKTOP-ABC"))
        assertEquals("DESKTOP_ABC", clipDeviceName("DESKTOP_ABC"))
        assertEquals("书房－2", clipDeviceName(null, "书房－2"))
        assertEquals("书房＿2", clipDeviceName(null, "书房＿2"))
        assertEquals("书房2", clipDeviceName("书房-2", "书房2"))
        assertEquals("书房2", clipDeviceName(null, "书房2"))
        // 非法自定义名回退到清洗后的主机名，而不是把符号带进广播。
        assertEquals("MyPC", clipDeviceName("My PC", "bad.name"))
        val cjk = clipDeviceName("桌".repeat(40))
        assertEquals(21, cjk.length)
        assertTrue(cjk.toByteArray(Charsets.UTF_8).size <= 64)
        assertEquals(cjk, String(cjk.toByteArray(Charsets.UTF_8), Charsets.UTF_8))
        assertNull(deviceNameError(""))
        assertNull(deviceNameError("书房2"))
        assertNull(deviceNameError("书房-2"))
        assertNull(deviceNameError("书房－2"))
        assertNull(deviceNameError("书房_2"))
        assertNull(deviceNameError("书房＿2"))
        assertTrue(deviceNameError("书房 2") != null)
        assertTrue(deviceNameError("bad.name") != null)
    }

    @Test
    fun `config json escapes paths and carries the kernel fields`() {
        val json = clipConfigJson("C:\\Users\\甲\\opi", "书桌", tcpPort = 0, discoveryPort = 45987)
        val m = parseLine(json) ?: error("配置 JSON 解析失败：$json")
        assertEquals("C:\\Users\\甲\\opi", (m["data_dir"] as JVal.JStr).v)
        assertEquals("书桌", (m["device_name"] as JVal.JStr).v)
        assertEquals(0L, (m["tcp_port"] as JVal.JNum).v)
        assertEquals(45987L, (m["discovery_port"] as JVal.JNum).v)
    }
}
