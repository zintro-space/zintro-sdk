package space.zintro.widget

import android.content.Context
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.addCallback
import androidx.activity.result.contract.ActivityResultContracts
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import android.net.Uri
import android.view.View

/**
 * Ready-to-use full-screen widget host.
 *
 * It goes edge-to-edge so the IME inset is delivered to [ZintroWidgetView],
 * which keeps the composer above the keyboard. Apps that embed the view
 * themselves can do the same in their own activity.
 */
class ZintroWidgetActivity : ComponentActivity() {
    private var widgetView: ZintroWidgetView? = null
    private var configuration: ZintroWidgetConfiguration? = null
    private var minimizedForKeepAlive = false
    private var pendingFileCallback: ValueCallback<Array<Uri>>? = null

    private val fileChooser =
        registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { result ->
            val callback = pendingFileCallback
            pendingFileCallback = null
            if (callback == null) return@registerForActivityResult
            val uris = if (result.resultCode == RESULT_OK && result.data != null) {
                WebChromeClient.FileChooserParams.parseResult(result.resultCode, result.data)
            } else {
                null
            }
            callback.onReceiveValue(uris)
        }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ZintroWidgetSystemBars.configure(window)

        val configuration = readConfiguration(intent)
        if (configuration == null) {
            finish()
            return
        }
        this.configuration = configuration

        val view = ZintroWidgetView(this).apply {
            applyImeInsets = true
            applySystemBarInsets = true
            onEvent = { event ->
                if (event == ZintroWidgetEvent.Minimize) {
                    if (configuration.effectiveKeepAlive) {
                        minimizeForKeepAlive()
                    } else {
                        finish()
                    }
                }
            }
            onFileChooser = { callback, params ->
                pendingFileCallback?.onReceiveValue(null)
                pendingFileCallback = callback
                fileChooser.launch(params.createIntent())
            }
        }
        widgetView = view
        setContentView(view)
        view.requestApplyInsets()
        view.load(configuration)

        onBackPressedDispatcher.addCallback(this) {
            val webView = widgetView?.webView
            if (webView?.canGoBack() == true) {
                webView.goBack()
            } else {
                finish()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val next = readConfiguration(intent) ?: return
        if (next.publicId != configuration?.publicId) {
            widgetView?.destroy()
            widgetView = null
            configuration = next
            minimizedForKeepAlive = false
            val view = ZintroWidgetView(this).apply {
                applyImeInsets = true
                applySystemBarInsets = true
                onEvent = { event ->
                    if (event == ZintroWidgetEvent.Minimize) {
                        if (next.effectiveKeepAlive) minimizeForKeepAlive() else finish()
                    }
                }
                onFileChooser = { callback, params ->
                    pendingFileCallback?.onReceiveValue(null)
                    pendingFileCallback = callback
                    fileChooser.launch(params.createIntent())
                }
            }
            widgetView = view
            setContentView(view)
            view.requestApplyInsets()
            view.load(next)
            return
        }
        restoreWidget()
    }

    /** Restores a hidden keep-alive widget after it was minimized. */
    fun restoreWidget() {
        val view = widgetView ?: return
        minimizedForKeepAlive = false
        view.visibility = View.VISIBLE
        view.restore()
    }

    private fun minimizeForKeepAlive() {
        minimizedForKeepAlive = true
        widgetView?.visibility = View.GONE
    }

    override fun onPause() {
        widgetView?.setAppForeground(false)
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        widgetView?.setAppForeground(true)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        widgetView?.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        pendingFileCallback?.onReceiveValue(null)
        pendingFileCallback = null
        minimizedForKeepAlive = false
        widgetView?.destroy()
        widgetView = null
        configuration = null
        super.onDestroy()
    }

    companion object {
        private const val EXTRA_PUBLIC_ID = "zintro.publicId"
        private const val EXTRA_WIDGET_ORIGIN = "zintro.widgetOrigin"
        private const val EXTRA_API_ORIGIN = "zintro.apiOrigin"
        private const val EXTRA_SITE_ORIGIN = "zintro.siteOrigin"
        private const val EXTRA_HIDE_PREFILL = "zintro.hidePrefill"
        private const val EXTRA_PREFILL = "zintro.prefill"
        private const val EXTRA_PAGE_PATH = "zintro.pagePath"
        private const val EXTRA_THEME_COLOR = "zintro.themeColor"
        private const val EXTRA_THEME_COLOR_END = "zintro.themeColorEnd"
        private const val EXTRA_PANEL_CORNERS = "zintro.panelCorners"
        private const val EXTRA_CHAT_LOCALE = "zintro.chatLocale"
        private const val EXTRA_KEEP_ALIVE_WHEN_MINIMIZED = "zintro.keepAliveWhenMinimized"
        private const val EXTRA_MONITOR_INCOMING = "zintro.monitorIncoming"
        private const val EXTRA_SDK = "zintro.sdk"

        fun intent(context: Context, configuration: ZintroWidgetConfiguration): Intent =
            Intent(context, ZintroWidgetActivity::class.java).apply {
                putExtra(EXTRA_PUBLIC_ID, configuration.publicId)
                putExtra(EXTRA_WIDGET_ORIGIN, configuration.widgetOrigin)
                putExtra(EXTRA_API_ORIGIN, configuration.apiOrigin)
                putExtra(EXTRA_SITE_ORIGIN, configuration.siteOrigin)
                putExtra(EXTRA_HIDE_PREFILL, configuration.hidePrefill)
                putExtra(EXTRA_PAGE_PATH, configuration.pagePath)
                putExtra(EXTRA_THEME_COLOR, configuration.themeColor)
                putExtra(EXTRA_THEME_COLOR_END, configuration.themeColorEnd)
                putExtra(EXTRA_PANEL_CORNERS, configuration.panelCorners)
                putExtra(EXTRA_CHAT_LOCALE, configuration.chatLocale)
                putExtra(EXTRA_KEEP_ALIVE_WHEN_MINIMIZED, configuration.keepAliveWhenMinimized)
                putExtra(EXTRA_MONITOR_INCOMING, configuration.monitorIncoming)
                putExtra(EXTRA_SDK, configuration.sdk)
                if (configuration.prefill.isNotEmpty()) {
                    putExtra(
                        EXTRA_PREFILL,
                        Bundle().apply {
                            configuration.prefill.forEach { (key, value) -> putString(key, value) }
                        },
                    )
                }
            }

        private fun readConfiguration(intent: Intent?): ZintroWidgetConfiguration? {
            val publicId = intent?.getStringExtra(EXTRA_PUBLIC_ID).orEmpty()
            if (publicId.isBlank()) return null
            val prefillExtra = intent?.getBundleExtra(EXTRA_PREFILL)
            val prefill = prefillExtra?.let { bundle ->
                bundle.keySet().associateWith { bundle.getString(it).orEmpty() }
            }.orEmpty()
            return runCatching {
                ZintroWidgetConfiguration(
                    publicId = publicId,
                    widgetOrigin = intent?.getStringExtra(EXTRA_WIDGET_ORIGIN)
                        .orEmpty()
                        .ifBlank { ZintroWidgetConfiguration.DEFAULT_WIDGET_ORIGIN },
                    apiOrigin = intent?.getStringExtra(EXTRA_API_ORIGIN)?.takeIf { it.isNotBlank() },
                    siteOrigin = intent?.getStringExtra(EXTRA_SITE_ORIGIN)
                        .orEmpty()
                        .ifBlank { ZintroWidgetConfiguration.DEFAULT_SITE_ORIGIN },
                    hidePrefill = intent?.getBooleanExtra(EXTRA_HIDE_PREFILL, false) == true,
                    prefill = prefill,
                    pagePath = intent?.getStringExtra(EXTRA_PAGE_PATH),
                    themeColor = intent?.getStringExtra(EXTRA_THEME_COLOR),
                    themeColorEnd = intent?.getStringExtra(EXTRA_THEME_COLOR_END),
                    panelCorners = intent?.getStringExtra(EXTRA_PANEL_CORNERS)
                        ?: ZintroWidgetConfiguration.PANEL_CORNERS_ROUNDED,
                    chatLocale = intent?.getStringExtra(EXTRA_CHAT_LOCALE),
                    keepAliveWhenMinimized = intent?.getBooleanExtra(
                        EXTRA_KEEP_ALIVE_WHEN_MINIMIZED,
                        false,
                    ) == true,
                    monitorIncoming = intent?.getBooleanExtra(EXTRA_MONITOR_INCOMING, false) == true,
                    sdk = intent?.getStringExtra(EXTRA_SDK)
                        ?: ZintroWidgetConfiguration.DEFAULT_SDK,
                )
            }.getOrNull()
        }
    }
}
