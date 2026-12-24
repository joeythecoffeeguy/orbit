package com.sachind6.orbit

import android.annotation.SuppressLint
import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.view.WindowManager
import android.webkit.CookieManager
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient

/**
 * Google's own sign-in page, shown so the person can sign in to YouTube
 * Music. The app never sees the password: once the page lands on
 * music.youtube.com, the YouTube cookies are handed back to Flutter and the
 * web view's own copy of every cookie is wiped.
 */
class YtMusicLoginActivity : Activity() {
    private var webView: WebView? = null

    @SuppressLint("SetJavaScriptEnabled")
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        val cookies = CookieManager.getInstance()
        cookies.setAcceptCookie(true)
        val view = WebView(this)
        webView = view
        view.settings.javaScriptEnabled = true
        view.settings.domStorageEnabled = true
        // Google refuses sign-in from a browser that says it is a web view.
        view.settings.userAgentString =
            view.settings.userAgentString.replace("; wv", "")
        view.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(
                view: WebView,
                request: WebResourceRequest,
            ): Boolean = request.url.scheme != "https"

            override fun onPageFinished(view: WebView, url: String) {
                if (!url.startsWith("https://music.youtube.com/")) return
                val cookie = cookies.getCookie("https://music.youtube.com")
                if (cookie == null || !cookie.contains("SAPISID=")) return
                setResult(RESULT_OK, Intent().putExtra(EXTRA_COOKIE, cookie))
                finish()
            }
        }
        setContentView(view)
        view.loadUrl(SIGN_IN_URL)
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        val view = webView
        if (view != null && view.canGoBack()) {
            view.goBack()
        } else {
            @Suppress("DEPRECATION")
            super.onBackPressed()
        }
    }

    override fun onDestroy() {
        // Nothing of the Google session stays in the web view.
        CookieManager.getInstance().removeAllCookies(null)
        CookieManager.getInstance().flush()
        webView?.apply {
            stopLoading()
            clearHistory()
            clearCache(true)
            destroy()
        }
        webView = null
        super.onDestroy()
    }

    companion object {
        const val EXTRA_COOKIE = "cookie"
        const val REQUEST_CODE = 0x5954
        private const val SIGN_IN_URL =
            "https://accounts.google.com/ServiceLogin?ltmpl=music" +
                "&service=youtube&passive=true" +
                "&continue=https%3A%2F%2Fmusic.youtube.com%2F"
    }
}
