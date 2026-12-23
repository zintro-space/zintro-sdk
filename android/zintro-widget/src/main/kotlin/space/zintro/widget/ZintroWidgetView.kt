package space.zintro.widget

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.ContextWrapper
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.Outline
import android.net.Uri
import android.os.Looper
import android.util.AttributeSet
import android.view.View
import android.view.ViewOutlineProvider
import android.webkit.PermissionRequest
import android.webkit.ValueCallback
import android.webkit.WebChromeClient
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsAnimationCompat
import androidx.core.view.WindowInsetsCompat
import androidx.webkit.JavaScriptReplyProxy
import androidx.webkit.WebMessageCompat
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import org.json.JSONObject
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max

/**
 * Hosts the web widget in a WebView sized above the IME.
 *
 * The WebView receives the IME inset as bottom padding while the activity is
 * edge-to-edge. The CSS viewport shrinks with the keyboard, so `100dvh`, safe
 * areas and the composer reflow together. Width is never touched.
 */
class ZintroWidgetView @JvmOverloads constructor(
    context: Context,
    attrs: AttributeSet? = null,
) : FrameLayout(context, attrs) {

    val webView: WebView = WebView(context)
    private val widgetAudio = ZintroWidgetAudio(context)

    /** Called for every allow-listed widget event. */
    var onEvent: ((ZintroWidgetEvent) -> Unit)? = null

    /** Called for links that must leave the widget. */
    var onExternalLink: ((Uri) -> Unit)? = null

    /**
     * Optional host hook for file inputs. Receives the WebView callback and the
     * chooser params so the host can launch a modern activity-result picker.
     * When null the view starts the system picker if it can find an Activity;
     * the host must then forward onActivityResult.
     */
    var onFileChooser: ((
        callback: ValueCallback<Array<Uri>>,
        params: WebChromeClient.FileChooserParams,
    ) -> Unit)? = null

    var applyImeInsets: Boolean = true
    var applySystemBarInsets: Boolean = false

    /**
     * Sends the configuration prefill and `open` as soon as the widget reports
     * `ready`, matching the web embed and the iOS controller. Set false if the
     * host wants to drive the handshake itself via [send].
     */
    var autoHandshake: Boolean = true

    private var configuration: ZintroWidgetConfiguration? = null
    private var panelCorners = ZintroWidgetConfiguration.PANEL_CORNERS_ROUNDED
    private var isReady = false
    private val pendingCommands = mutableListOf<ZintroWidgetCommand>()
    private var fallbackScript: String? = null
    private var pendingFileCallback: ValueCallback<Array<Uri>>? = null
    private var pendingAudioPermissionRequest: PermissionRequest? = null
    private var statusBarInset = 0
    private var navigationBarInset = 0
    private var imeInset = 0
    private var safeTop = 0
    private var safeBottom = 0
    private var keyboardOpen = false
    private var lastSafeTop = -1
    private var lastSafeBottom = -1
    private var lastKeyboardOpen = false
    private val bridgeInstalled = AtomicBoolean(false)
    private var destroyed = false

    init {
        addView(webView, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT))
        setBackgroundColor(Color.WHITE)
        webView.setBackgroundColor(Color.WHITE)
        configureWebView()
        configureInsets()
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        ViewCompat.requestApplyInsets(this)
    }

    override fun onDetachedFromWindow() {
        super.onDetachedFromWindow()
        widgetAudio.restore()
    }

    private fun configureWebView() {
        with(webView.settings) {
            javaScriptEnabled = true
            domStorageEnabled = true
            mediaPlaybackRequiresUserGesture = false
            mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
            allowFileAccess = false
            allowContentAccess = false
            javaScriptCanOpenWindowsAutomatically = false
            setSupportMultipleWindows(false)
            setSupportZoom(false)
            builtInZoomControls = false
            displayZoomControls = false
            cacheMode = WebSettings.LOAD_DEFAULT
            userAgentString = "$userAgentString ZintroWidgetAndroid/${ZintroWidgetBridge.SCRIPT_VERSION}"
        }
        webView.webViewClient = WidgetWebViewClient()
        webView.webChromeClient = WidgetChromeClient()
    }

    private fun configureInsets() {
        ViewCompat.setOnApplyWindowInsetsListener(this) { _, insets ->
            statusBarInset = insets.getInsets(WindowInsetsCompat.Type.statusBars()).top
            navigationBarInset = insets.getInsets(WindowInsetsCompat.Type.navigationBars()).bottom
            imeInset = insets.getInsets(WindowInsetsCompat.Type.ime()).bottom
            applyInsets()
            insets
        }
        ViewCompat.setWindowInsetsAnimationCallback(
            this,
            object : WindowInsetsAnimationCompat.Callback(DISPATCH_MODE_CONTINUE_ON_SUBTREE) {
                override fun onProgress(
                    insets: WindowInsetsCompat,
                    runningAnimations: MutableList<WindowInsetsAnimationCompat>,
                ): WindowInsetsCompat {
                    statusBarInset = insets.getInsets(WindowInsetsCompat.Type.statusBars()).top
                    navigationBarInset = insets.getInsets(WindowInsetsCompat.Type.navigationBars()).bottom
                    imeInset = insets.getInsets(WindowInsetsCompat.Type.ime()).bottom
                    applyInsets()
                    return insets
                }
            },
        )
        ViewCompat.requestApplyInsets(this)
    }

    private fun applyInsets() {
        val top = if (applySystemBarInsets) statusBarInset else 0
        val imeVisible = applyImeInsets && imeInset > 0
        val bottom = if (applySystemBarInsets && !imeVisible) navigationBarInset else 0
        val bottomMargin = if (applyImeInsets) imeInset else 0
        val params = webView.layoutParams as LayoutParams
        if (params.bottomMargin != bottomMargin) {
            params.bottomMargin = bottomMargin
            webView.layoutParams = params
        }
        safeTop = top
        safeBottom = bottom
        keyboardOpen = imeVisible
        val changed = lastSafeTop != safeTop ||
            lastSafeBottom != safeBottom ||
            lastKeyboardOpen != keyboardOpen
        lastSafeTop = safeTop
        lastSafeBottom = safeBottom
        lastKeyboardOpen = keyboardOpen
        if (changed && isReady) {
            evaluate(ZintroWidgetCommand.SafeArea(safeTop, safeBottom, keyboardOpen))
        }
    }

    /** Installs the bridge and loads the widget page for [configuration]. */
    fun load(configuration: ZintroWidgetConfiguration) {
        if (destroyed) return
        this.configuration = configuration
        panelCorners = configuration.normalizedPanelCorners
        applyPanelShape()
        installBridge(configuration)
        webView.loadUrl(ZintroWidgetUrl.build(configuration))
    }

    private fun applyPanelShape() {
        if (panelCorners != ZintroWidgetConfiguration.PANEL_CORNERS_ROUNDED) {
            clipToOutline = false
            outlineProvider = ViewOutlineProvider.BACKGROUND
            return
        }
        val radius = 26f * resources.displayMetrics.density
        outlineProvider = object : ViewOutlineProvider() {
            override fun getOutline(view: View, outline: Outline) {
                // Extend the outline below the view so only the top corners
                // are rounded while the footer stays flush to the screen.
                outline.setRoundRect(
                    0,
                    0,
                    view.width,
                    (view.height + radius).toInt(),
                    radius,
                )
            }
        }
        clipToOutline = true
    }

    override fun onSizeChanged(width: Int, height: Int, oldWidth: Int, oldHeight: Int) {
        super.onSizeChanged(width, height, oldWidth, oldHeight)
        applyPanelShape()
    }

    private fun installBridge(configuration: ZintroWidgetConfiguration) {
        if (!bridgeInstalled.compareAndSet(false, true)) return
        val origin = ZintroWidgetUrl.normalizedOrigin(configuration.widgetOrigin)
            ?: ZintroWidgetUrl.allowedOrigin(configuration.widgetOrigin)

        if (WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)) {
            WebViewCompat.addWebMessageListener(
                webView,
                ZintroWidgetBridge.MESSAGE_HANDLER_NAME,
                setOf(origin),
                object : WebViewCompat.WebMessageListener {
                    override fun onPostMessage(
                        view: WebView,
                        message: WebMessageCompat,
                        sourceOrigin: Uri,
                        isMainFrame: Boolean,
                        replyProxy: JavaScriptReplyProxy,
                    ) {
                        if (!isMainFrame) return
                        handleBridgePayload(message.data)
                    }
                },
            )
        } else {
            // Legacy WebViews only: a JS interface is visible to every page
            // loaded in this WebView, so handleBridgePayload also checks the
            // current URL host before accepting a payload.
            webView.addJavascriptInterface(Bridge(), "ZintroWidgetAndroid")
        }

        val script = ZintroWidgetBridge.documentStartScript
        if (WebViewFeature.isFeatureSupported(WebViewFeature.DOCUMENT_START_SCRIPT)) {
            WebViewCompat.addDocumentStartJavaScript(webView, script, setOf(origin))
        } else {
            // `onPageStarted` injection is later than document start, so the
            // shim is re-injected on every main-frame navigation.
            fallbackScript = script
        }
    }

    private fun handleBridgePayload(raw: String?) {
        if (raw.isNullOrBlank()) return
        // Only the widget page may talk to the host bridge. Compare scheme,
        // host and port so a different origin on the same host cannot.
        val configuration = configuration ?: return
        val currentUrl = webView.url ?: return
        if (ZintroWidgetUrl.normalizedOrigin(currentUrl) !=
            ZintroWidgetUrl.normalizedOrigin(configuration.widgetOrigin)
        ) {
            return
        }
        val root = runCatching { JSONObject(raw) }.getOrNull() ?: return
        if (root.optString("kind") != "widget") return
        val data = root.optJSONObject("data") ?: return
        val type = data.optString("type")
        val publicId = data.optString("publicId").takeIf { it.isNotBlank() }
        val event = ZintroWidgetEvent.from(type, publicId) ?: return
        post { deliver(event) }
    }

    private fun deliver(event: ZintroWidgetEvent) {
        if (destroyed) return
        if (event == ZintroWidgetEvent.Ready) {
            isReady = true
            evaluate(ZintroWidgetCommand.SafeArea(safeTop, safeBottom, keyboardOpen))
            val queued = pendingCommands.toList()
            pendingCommands.clear()
            queued.forEach(::evaluate)
            if (autoHandshake) sendHandshake()
        }
        onEvent?.invoke(event)
    }

    private fun sendHandshake() {
        val configuration = configuration ?: return
        handshakePrefillCommand(configuration)?.let(::evaluate)
        evaluate(ZintroWidgetCommand.Open)
    }

    /** Queues commands until the widget reports ready, so callers cannot race it. */
    fun send(command: ZintroWidgetCommand) {
        if (destroyed) return
        if (!isReady) {
            pendingCommands += command
            return
        }
        evaluate(command)
    }

    private fun evaluate(command: ZintroWidgetCommand) {
        // WebView calls must run on the UI thread; hosts may send from any.
        if (Looper.myLooper() != Looper.getMainLooper()) {
            post { evaluate(command) }
            return
        }
        webView.evaluateJavascript(command.toJavaScript(), null)
    }

    /**
     * Forward the host's file-picker result. Returns true when this view owned
     * the request.
     */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != FILE_CHOOSER_REQUEST) return false
        val callback = pendingFileCallback ?: return true
        pendingFileCallback = null
        val result = if (resultCode == Activity.RESULT_OK) {
            WebChromeClient.FileChooserParams.parseResult(resultCode, data)
        } else {
            null
        }
        callback.onReceiveValue(result)
        return true
    }

    /**
     * Forward `Activity.onRequestPermissionsResult` here when embedding the view
     * in a custom host activity. Returns true when the requestCode belonged to
     * the widget's microphone prompt.
     */
    fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != RECORD_AUDIO_REQUEST) return false
        val pending = pendingAudioPermissionRequest ?: return true
        pendingAudioPermissionRequest = null
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted) {
            widgetAudio.activateForVoiceCapture()
            pending.grant(arrayOf(PermissionRequest.RESOURCE_AUDIO_CAPTURE))
        } else {
            pending.deny()
        }
        return true
    }

    /** Releases the WebView. The view is not usable afterwards. */
    fun destroy() {
        if (destroyed) return
        destroyed = true
        widgetAudio.restore()
        pendingCommands.clear()
        pendingFileCallback?.onReceiveValue(null)
        pendingFileCallback = null
        pendingAudioPermissionRequest?.deny()
        pendingAudioPermissionRequest = null
        ViewCompat.setWindowInsetsAnimationCallback(this, null)
        ViewCompat.setOnApplyWindowInsetsListener(this, null)
        webView.stopLoading()
        webView.webViewClient = WebViewClient()
        webView.webChromeClient = null
        webView.removeJavascriptInterface("ZintroWidgetAndroid")
        removeView(webView)
        webView.destroy()
    }

    private inner class Bridge {
        @android.webkit.JavascriptInterface
        fun postMessage(payload: String?) {
            post { handleBridgePayload(payload) }
        }
    }

    private inner class WidgetWebViewClient : WebViewClient() {
        override fun shouldOverrideUrlLoading(
            view: WebView,
            request: WebResourceRequest,
        ): Boolean {
            if (!request.isForMainFrame) return false
            val url = request.url
            val scheme = url.scheme?.lowercase()
            if (scheme != "http" && scheme != "https") {
                openExternal(url)
                return true
            }
            val configuration = configuration ?: return false
            if (request.hasGesture() && !ZintroWidgetUrl.isTrustedHost(url.toString(), configuration)) {
                openExternal(url)
                return true
            }
            return false
        }

        override fun onPageStarted(view: WebView, url: String?, favicon: android.graphics.Bitmap?) {
            super.onPageStarted(view, url, favicon)
            // A new document has not sent `ready` yet; queue commands again.
            isReady = false
            fallbackScript?.let { script -> view.evaluateJavascript(script, null) }
        }
    }

    private inner class WidgetChromeClient : WebChromeClient() {
        override fun onPermissionRequest(request: PermissionRequest) {
            if (!request.resources.contains(PermissionRequest.RESOURCE_AUDIO_CAPTURE)) {
                request.deny()
                return
            }
            val activity = context.findActivity()
            if (activity == null) {
                request.deny()
                return
            }
            if (
                ContextCompat.checkSelfPermission(
                    activity,
                    Manifest.permission.RECORD_AUDIO,
                ) == PackageManager.PERMISSION_GRANTED
            ) {
                widgetAudio.activateForVoiceCapture()
                request.grant(arrayOf(PermissionRequest.RESOURCE_AUDIO_CAPTURE))
                return
            }
            // Ask the host activity for the Android runtime permission, then
            // grant or deny the WebView capture request with the user's answer.
            pendingAudioPermissionRequest?.deny()
            pendingAudioPermissionRequest = request
            ActivityCompat.requestPermissions(
                activity,
                arrayOf(Manifest.permission.RECORD_AUDIO),
                RECORD_AUDIO_REQUEST,
            )
        }

        override fun onShowFileChooser(
            webView: WebView,
            filePathCallback: ValueCallback<Array<Uri>>,
            fileChooserParams: FileChooserParams,
        ): Boolean {
            onFileChooser?.let { handler ->
                handler(filePathCallback, fileChooserParams)
                return true
            }
            val activity = context.findActivity() ?: return false
            pendingFileCallback?.onReceiveValue(null)
            pendingFileCallback = filePathCallback
            activity.startActivityForResult(fileChooserParams.createIntent(), FILE_CHOOSER_REQUEST)
            return true
        }
    }

    private fun openExternal(url: Uri) {
        val handler = onExternalLink
        if (handler != null) {
            handler(url)
            return
        }
        runCatching {
            context.startActivity(Intent(Intent.ACTION_VIEW, url).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
        }
    }

    companion object {
        const val FILE_CHOOSER_REQUEST = 4_842
        const val RECORD_AUDIO_REQUEST = 4_843
    }
}

/**
 * The prefill command sent on `ready`. `hidePrefill` only controls the
 * `hide_prefill` URL flag (and therefore which fields are hidden); it must
 * never erase the values the host supplied for storage and submit.
 */
internal fun handshakePrefillCommand(
    configuration: ZintroWidgetConfiguration,
): ZintroWidgetCommand.Prefill? {
    val hasTheme = configuration.themeColor != null && configuration.themeColorEnd != null
    val hasPagePath = configuration.normalizedPagePath != null
    val prefill = configuration.normalizedPrefill
    if (prefill.isEmpty() && !hasTheme && !hasPagePath) return null
    return ZintroWidgetCommand.Prefill(
        prefill = prefill,
        themeColor = configuration.themeColor,
        themeColorEnd = configuration.themeColorEnd,
        pagePath = configuration.normalizedPagePath,
    )
}

internal tailrec fun Context.findActivity(): Activity? = when (this) {
    is Activity -> this
    is ContextWrapper -> baseContext.findActivity()
    else -> null
}
