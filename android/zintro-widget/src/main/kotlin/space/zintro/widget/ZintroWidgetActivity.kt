package space.zintro.widget

import android.content.Context
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.addCallback
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.view.WindowCompat
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import android.net.Uri

/**
 * Ready-to-use full-screen widget host.
 *
 * It goes edge-to-edge so the IME inset is delivered to [ZintroWidgetView],
 * which keeps the composer above the keyboard. Apps that embed the view
 * themselves can do the same in their own activity.
 */
class ZintroWidgetActivity : ComponentActivity() {
    private var widgetView: ZintroWidgetView? = null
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
        WindowCompat.setDecorFitsSystemWindows(window, false)

        val configuration = readConfiguration(intent)
        if (configuration == null) {
            finish()
            return
        }

        val view = ZintroWidgetView(this).apply {
            applyImeInsets = true
            applySystemBarInsets = true
            onEvent = { event ->
                if (event == ZintroWidgetEvent.Minimize) finish()
            }
            onFileChooser = { callback, params ->
                pendingFileCallback?.onReceiveValue(null)
                pendingFileCallback = callback
                fileChooser.launch(params.createIntent())
            }
        }
        widgetView = view
        setContentView(view)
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
        widgetView?.destroy()
        widgetView = null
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
                )
            }.getOrNull()
        }
    }
}
