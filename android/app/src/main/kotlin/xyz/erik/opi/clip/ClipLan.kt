// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.clip

import android.content.Context
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import java.net.Inet4Address

/**
 * 本机 Wi-Fi/以太网 IPv4。默认出口在「Wi-Fi 无外网 + 蜂窝/VPN 在线」时可能是
 * 蜂窝或 VPN，拿它推 /24 会广播到错误网段；这里优先 Wi-Fi 接口的站点本地地址。
 */
internal data class LanAddr(val ip: String, val prefix: Int)

internal fun clipLocalAddress(context: Context): LanAddr? {
    val cm = context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
        ?: return null
    fun links(network: android.net.Network): List<Pair<Inet4Address, Int>> =
        cm.getLinkProperties(network)?.linkAddresses.orEmpty().mapNotNull { link ->
            (link.address as? Inet4Address)
                ?.takeIf { !it.isLoopbackAddress && !it.isLinkLocalAddress }
                ?.let { it to link.prefixLength }
        }

    // VPN/蜂窝不参与局域网广播：开着 VPN 时「默认网络」往往不是 Wi-Fi。
    val lanNets = cm.allNetworks.filter { network ->
        val caps = cm.getNetworkCapabilities(network) ?: return@filter false
        !caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)
    }
    val wifi = lanNets.firstOrNull { network ->
        cm.getNetworkCapabilities(network)
            ?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
    }
    val ethernet = lanNets.firstOrNull { network ->
        cm.getNetworkCapabilities(network)
            ?.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) == true
    }
    val preferred = (wifi ?: ethernet)?.let { network ->
        links(network).firstOrNull { p -> p.first.isSiteLocalAddress }
    }
    val anyLocal = lanNets.asSequence()
        .flatMap { links(it).asSequence() }
        .firstOrNull { p -> p.first.isSiteLocalAddress }
    return (preferred ?: anyLocal)?.let { LanAddr(it.first.hostAddress ?: return null, it.second) }
}
