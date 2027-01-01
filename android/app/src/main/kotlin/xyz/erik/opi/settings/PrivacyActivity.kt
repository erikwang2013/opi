// SPDX-FileCopyrightText: 2026-2027 erik.xyz
// SPDX-License-Identifier: MIT

package xyz.erik.opi.settings

import android.app.Activity
import android.graphics.Color
import android.os.Bundle
import android.net.Uri
import xyz.erik.opi.i18n.UiLang
import android.util.TypedValue
import android.view.ViewGroup
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.LinearLayout
import android.widget.TextView

/**
 * 应用内隐私政策（2026-11-04 用户要求：关于里的隐私政策不要跳浏览器）。
 * 政策全文随包内置在 assets/privacy-{zh,en}.html（与 site/privacy 同步生成）：
 * 离线可读、不发起网络请求；WebView 关闭脚本与文件/内容访问，链接只允许本站 https。
 */
class PrivacyActivity : Activity() {
    private lateinit var web: WebView

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        UiLang.ensure(this)
        web = WebView(this).apply {
            settings.javaScriptEnabled = false
            settings.domStorageEnabled = false
            settings.allowFileAccess = false
            settings.allowContentAccess = false
            webViewClient = object : WebViewClient() {
                @Suppress("DEPRECATION")
                override fun shouldOverrideUrlLoading(view: WebView, url: String): Boolean {
                    val uri = Uri.parse(url)
                    if (uri.scheme == "https" && uri.host == "opi.erik.xyz") {
                        view.loadUrl(url)
                    }
                    // 非本站或非 https（mailto 等）也不外跳：隐私页只需要留在应用内。
                    return true
                }
            }
            val asset = if (UiLang.english) "privacy-en.html" else "privacy-zh.html"
            val html = runCatching {
                assets.open(asset).bufferedReader(Charsets.UTF_8).use { it.readText() }
            }.getOrNull()
            if (html != null) {
                loadDataWithBaseURL("https://opi.erik.xyz/", html, "text/html", "utf-8", null)
            } else {
                loadDataWithBaseURL(
                    "https://opi.erik.xyz/",
                    "<html><body><p>${UiLang.t("Cannot load privacy policy")}</p></body></html>",
                    "text/html", "utf-8", null,
                )
            }
        }
        val bar = TextView(this).apply {
            text = UiLang.t("‹  Privacy policy")
            setTextColor(Color.WHITE)
            setBackgroundColor(0xFF2E8B80.toInt())
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 17f)
            setPadding(dp(16), dp(12), dp(16), dp(12))
            setOnClickListener { goBackOrFinish() }
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
            addView(
                bar,
                LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT,
                ),
            )
            addView(web, LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f))
        }
        setContentView(root)
    }

    private fun dp(value: Int): Int = (value * resources.displayMetrics.density).toInt()

    private fun goBackOrFinish() {
        if (this::web.isInitialized && web.canGoBack()) web.goBack() else finish()
    }

    @Deprecated("Deprecated in API 33; this Activity still supports the platform back key.")
    override fun onBackPressed() {
        goBackOrFinish()
    }
}
