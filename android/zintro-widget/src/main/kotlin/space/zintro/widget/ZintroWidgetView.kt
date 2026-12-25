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
import android.os.Build
import android.os.Handler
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
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsAnimationCompat
import androidx.core.view.WindowInsetsCompat
import androidx.webkit.JavaScriptReplyProxy
import androidx.webkit.WebMessageCompat
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import org.json.JSONObject
import java.util.UUID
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
    private val mainHandler = Handler(Looper.getMainLooper())

    /** Called for every allow-listed widget event. */
    var onEvent: ((ZintroWidgetEvent) -> Unit)? = null
    /** Tracks the visitor's expand/collapse toggle for host maximize events. */
    var isMaximized: Boolean = false
        private set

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

    /**
     * Optional host hook for WebView audio permission prompts using the
     * AndroidX Activity Result API. The host requests RECORD_AUDIO and reports
     * the answer through [onAudioPermissionResult].
     */
    var onAudioPermissionRequest: ((PermissionRequest) -> Unit)? = null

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
    private sealed class QueuedCommand {
        data class Legacy(val command: ZintroWidgetCommand) : QueuedCommand()
        data class Host(val command: ZintroWidgetCommand.HostCommand) : QueuedCommand()
    }
    private val pendingCommands = mutableListOf<QueuedCommand>()
    private val pendingHostCommands = mutableMapOf<String, ZintroWidgetCommandCallback>()
    private var pendingPushPermissionCallback: ((String) -> Unit)? = null
    private var fallbackScript: String? = null
    private var pendingFileCallback: ValueCallback<Array<Uri>>? = null
    private var pendingAudioPermissionRequest: PermissionRequest? = null
    private var pendingAudioPermissionTimeout: Runnable? = null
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
    private var closing = false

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
            evaluateQueued(QueuedCommand.Legacy(ZintroWidgetCommand.SafeArea(safeTop, safeBottom, keyboardOpen)))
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
        if (type == ZintroWidgetEvent.COMMAND_RESULT_TYPE) {
            val response = ZintroWidgetCommandResponse.from(data) ?: return
            post { deliverCommandResponse(response) }
            return
        }
        if (type == ZintroWidgetEvent.ENVELOPE_TYPE) {
            val event = ZintroWidgetEvent.fromEnvelope(
                data.optString("event"),
                data.optJSONObject("payload"),
            ) ?: return
            post { deliver(event) }
            return
        }
        val publicId = data.optString("publicId").takeIf { it.isNotBlank() }
        val event = ZintroWidgetEvent.from(type, publicId) ?: return
        post { deliver(event) }
    }

    private fun deliver(event: ZintroWidgetEvent) {
        if (destroyed) return
        if (event == ZintroWidgetEvent.Ready) {
            isReady = true
            evaluateQueued(QueuedCommand.Legacy(ZintroWidgetCommand.SafeArea(safeTop, safeBottom, keyboardOpen)))
            val queued = pendingCommands.toList()
            pendingCommands.clear()
            queued.forEach(::evaluateQueued)
            if (autoHandshake) sendHandshake()
        }
        if (event == ZintroWidgetEvent.Maximize) {
            isMaximized = !isMaximized
        }
        onEvent?.invoke(event)
    }

    private fun deliverCommandResponse(response: ZintroWidgetCommandResponse) {
        val callback = pendingHostCommands.remove(response.id) ?: return
        if (response.ok) {
            callback(response.result, null)
        } else {
            callback(
                null,
                response.error ?: ZintroWidgetCommandError(
                    code = "widget_error",
                    message = "Widget command failed",
                ),
            )
        }
    }

    private fun sendHandshake() {
        val configuration = configuration ?: return
        handshakePrefillCommand(configuration)?.let {
            evaluateQueued(QueuedCommand.Legacy(it))
        }
        evaluateQueued(QueuedCommand.Legacy(ZintroWidgetCommand.Open))
    }

    /** Reports host app foreground/background changes to the widget page. */
    fun setAppForeground(foreground: Boolean) {
        send(ZintroWidgetCommand.AppForeground(foreground))
    }

    /** Queues commands until the widget reports ready, so callers cannot race it. */
    fun send(command: ZintroWidgetCommand) {
        if (destroyed) return
        val queued = QueuedCommand.Legacy(command)
        if (!isReady) {
            pendingCommands += queued
            return
        }
        evaluateQueued(queued)
    }

    private fun evaluateQueued(queued: QueuedCommand) {
        // WebView calls must run on the UI thread; hosts may send from any.
        if (Looper.myLooper() != Looper.getMainLooper()) {
            post { evaluateQueued(queued) }
            return
        }
        when (queued) {
            is QueuedCommand.Legacy -> webView.evaluateJavascript(queued.command.toJavaScript(), null)
            is QueuedCommand.Host -> webView.evaluateJavascript(queued.command.toJavaScript(), null)
        }
    }

    private fun sendHostCommand(
        commandName: String,
        args: JSONObject = JSONObject(),
        callback: ZintroWidgetCommandCallback?,
    ): String {
        val id = UUID.randomUUID().toString()
        val host = ZintroWidgetCommand.HostCommand(id, commandName, args)
        if (destroyed) {
            callback?.invoke(
                null,
                ZintroWidgetCommandError("destroyed", "Widget is not available", false, "command"),
            )
            return id
        }
        if (callback != null) {
            pendingHostCommands[id] = callback
        }
        val queued = QueuedCommand.Host(host)
        if (!isReady) {
            pendingCommands += queued
        } else {
            evaluateQueued(queued)
        }
        return id
    }

    /** Authoritative widget-wide and per-conversation unread snapshot. */
    fun getUnread(
        publicId: String? = null,
        callback: ZintroWidgetCommandCallback,
    ): String {
        val args = JSONObject()
        publicId?.trim()?.takeIf { it.isNotEmpty() }?.take(200)?.let { args.put("publicId", it) }
        return sendHostCommand("getUnread", args, callback)
    }

    /** Clears unread for one conversation, or all when omitted. */
    fun markRead(
        conversationId: String? = null,
        callback: ZintroWidgetCommandCallback,
    ): String {
        val args = JSONObject()
        conversationId?.trim()?.takeIf { it.isNotEmpty() }?.take(120)?.let {
            args.put("conversationId", it)
        }
        return sendHostCommand("markRead", args, callback)
    }

    /** Opens an exact conversation, optionally focusing a message. */
    fun openConversation(
        publicId: String? = null,
        conversationId: String,
        messageId: String? = null,
        notificationOpened: Boolean = false,
        callback: ZintroWidgetCommandCallback,
    ): String {
        val normalizedConversation = conversationId.trim().take(120)
        if (normalizedConversation.isEmpty()) {
            callback(
                null,
                ZintroWidgetCommandError("invalid_arguments", "conversationId is required", false, "navigation"),
            )
            return ""
        }
        val args = JSONObject().put("conversationId", normalizedConversation)
        publicId?.trim()?.takeIf { it.isNotEmpty() }?.take(200)?.let { args.put("publicId", it) }
        messageId?.trim()?.takeIf { it.isNotEmpty() }?.take(120)?.let { args.put("messageId", it) }
        if (notificationOpened) args.put("notificationOpened", true)
        return sendHostCommand("openConversation", args, callback)
    }

    /** Current widget state snapshot. */
    fun getState(callback: ZintroWidgetCommandCallback): String =
        sendHostCommand("getState", JSONObject(), callback)

    /** Registers an APNs/FCM token; the widget page attaches signed identity. */
    fun registerPushToken(
        provider: String,
        platform: String,
        token: String,
        environment: String? = null,
        locale: String? = null,
        device: JSONObject? = null,
        callback: ZintroWidgetCommandCallback,
    ): String {
        val normalizedProvider = provider.trim().lowercase()
        val normalizedPlatform = platform.trim().lowercase()
        val normalizedToken = token.trim().take(4096)
        if (normalizedProvider != "apns" && normalizedProvider != "fcm") {
            callback(
                null,
                ZintroWidgetCommandError("invalid_provider", "provider must be apns or fcm", false, "push"),
            )
            return ""
        }
        if (normalizedPlatform != "ios" && normalizedPlatform != "android") {
            callback(
                null,
                ZintroWidgetCommandError("invalid_platform", "platform must be ios or android", false, "push"),
            )
            return ""
        }
        if (normalizedToken.isEmpty()) {
            callback(
                null,
                ZintroWidgetCommandError("invalid_token", "push token is required", false, "push"),
            )
            return ""
        }
        val args = JSONObject()
            .put("provider", normalizedProvider)
            .put("platform", normalizedPlatform)
            .put("token", normalizedToken)
        environment?.trim()?.takeIf { it.isNotEmpty() }?.take(16)?.let { args.put("environment", it) }
        locale?.trim()?.takeIf { it.isNotEmpty() }?.take(35)?.let { args.put("locale", it) }
        if (device != null) args.put("device", device)
        return sendHostCommand("registerPushToken", args, callback)
    }

    fun unregisterPushToken(
        provider: String,
        token: String,
        platform: String? = null,
        callback: ZintroWidgetCommandCallback,
    ): String {
        val normalizedProvider = provider.trim().lowercase()
        val normalizedToken = token.trim().take(4096)
        if (normalizedProvider != "apns" && normalizedProvider != "fcm") {
            callback(
                null,
                ZintroWidgetCommandError("invalid_provider", "provider must be apns or fcm", false, "push"),
            )
            return ""
        }
        if (normalizedToken.isEmpty()) {
            callback(
                null,
                ZintroWidgetCommandError("invalid_token", "push token is required", false, "push"),
            )
            return ""
        }
        val args = JSONObject()
            .put("provider", normalizedProvider)
            .put("token", normalizedToken)
        platform?.trim()?.takeIf { it.isNotEmpty() }?.take(16)?.lowercase()?.let {
            args.put("platform", it)
        }
        return sendHostCommand("unregisterPushToken", args, callback)
    }

    /** Handles a notification tap and opens the exact conversation/message. */
    fun handleNotificationOpened(
        payload: JSONObject,
        callback: ZintroWidgetCommandCallback,
    ): String {
        val data = notificationPayloadData(payload)
        val publicId = firstString(data, "publicId", "public_id")
        val conversationId = firstString(data, "conversationId", "conversation_id")
        val messageId = firstString(data, "messageId", "message_id")
        if (conversationId.isNullOrBlank()) {
            callback(
                null,
                ZintroWidgetCommandError("invalid_arguments", "conversationId is required", false, "navigation"),
            )
            return ""
        }
        return openConversation(
            publicId = publicId,
            conversationId = conversationId,
            messageId = messageId,
            notificationOpened = true,
            callback = callback,
        )
    }

    private fun notificationPayloadData(payload: JSONObject): JSONObject {
        val result = JSONObject()
        payload.keys().forEach { key -> result.put(key, payload.opt(key)) }
        for (containerKey in listOf("data", "payload")) {
            val nested = payload.optJSONObject(containerKey)
            if (nested != null) {
                nested.keys().forEach { key ->
                    if (!result.has(key)) result.put(key, nested.opt(key))
                }
            } else if (containerKey == "payload") {
                val raw = payload.optString(containerKey)
                if (raw.startsWith("{")) {
                    runCatching { JSONObject(raw) }.getOrNull()?.let { parsed ->
                        parsed.keys().forEach { key ->
                            if (!result.has(key)) result.put(key, parsed.opt(key))
                        }
                    }
                }
            }
        }
        return result
    }

    private fun firstString(data: JSONObject, vararg keys: String): String? {
        for (key in keys) {
            val value = data.opt(key)
            if (value is String && value.isNotBlank()) return value
        }
        return null
    }

    /** OS push notification permission status: granted|denied|prompt|unsupported. */
    fun getPushPermission(): String = pushPermissionStatus(context)

    /** Requests OS push permission and reports the resulting status string. */
    fun requestPushPermission(callback: (String) -> Unit) {
        val status = getPushPermission()
        if (status == "granted" || Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            deliverPushPermission(status, callback)
            return
        }
        val activity = context.findActivity()
        if (activity == null) {
            deliverPushPermission(status, callback)
            return
        }
        pendingPushPermissionCallback?.invoke(getPushPermission())
        pendingPushPermissionCallback = callback
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            PUSH_PERMISSION_REQUEST,
        )
    }

    /** Convenience overload returning the current status while requesting permission. */
    fun requestPushPermission(): String {
        val status = getPushPermission()
        requestPushPermission { }
        return status
    }

    private fun deliverPushPermission(status: String, callback: ((String) -> Unit)?) {
        val finish = {
            callback?.invoke(status)
            deliver(ZintroWidgetEvent.PushPermissionChanged(status))
        }
        if (Looper.myLooper() != Looper.getMainLooper()) {
            post { finish() }
        } else {
            finish()
        }
    }

    /** Shows a retained hidden WebView again after a keep-alive minimize. */
    fun restore() {
        visibility = View.VISIBLE
        if (isReady) {
            evaluateQueued(QueuedCommand.Legacy(ZintroWidgetCommand.Open))
        }
        requestApplyInsets()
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
        if (requestCode == PUSH_PERMISSION_REQUEST) {
            val callback = pendingPushPermissionCallback
            pendingPushPermissionCallback = null
            val status = if (grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            ) {
                "granted"
            } else {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    val activity = context.findActivity()
                    if (activity != null && ActivityCompat.shouldShowRequestPermissionRationale(
                            activity,
                            Manifest.permission.POST_NOTIFICATIONS,
                        )
                    ) {
                        "prompt"
                    } else {
                        "denied"
                    }
                } else {
                    getPushPermission()
                }
            }
            deliverPushPermission(status, callback)
            return true
        }
        if (requestCode != RECORD_AUDIO_REQUEST) return false
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        onAudioPermissionResult(granted)
        return true
    }

    private fun clearAudioPermissionTimeout() {
        pendingAudioPermissionTimeout?.let(::removeCallbacks)
        pendingAudioPermissionTimeout = null
    }

    /**
     * Stores one WebView audio-capture request and guarantees it is settled:
     * a missing host callback times out instead of leaving getUserMedia
     * pending forever.
     */
    private fun beginAudioPermissionRequest(request: PermissionRequest) {
        pendingAudioPermissionRequest?.deny()
        clearAudioPermissionTimeout()
        pendingAudioPermissionRequest = request
        val timeout = Runnable {
            if (pendingAudioPermissionRequest === request) {
                pendingAudioPermissionRequest = null
                pendingAudioPermissionTimeout = null
                request.deny()
            }
        }
        pendingAudioPermissionTimeout = timeout
        postDelayed(timeout, AUDIO_PERMISSION_TIMEOUT_MS)
    }

    /**
     * Completes the pending WebView audio-capture request from a host
     * permission result. Returns false when there is no pending request.
     */
    fun onAudioPermissionResult(granted: Boolean): Boolean {
        val pending = pendingAudioPermissionRequest ?: return false
        pendingAudioPermissionRequest = null
        clearAudioPermissionTimeout()
        if (granted) {
            widgetAudio.activateForVoiceCapture()
            pending.grant(arrayOf(PermissionRequest.RESOURCE_AUDIO_CAPTURE))
        } else {
            pending.deny()
        }
        return true
    }

    /** Tells the widget page to end any active call/share before teardown. */
    fun notifyClosing() {
        if (destroyed || !isReady) return
        webView.evaluateJavascript(ZintroWidgetCommand.Close.toJavaScript(), null)
    }

    /**
     * Graceful close used for user-initiated dismissals so the page can end
     * the active call with a keepalive request and stop capture first.
     */
    fun closeGracefully(onComplete: () -> Unit = {}) {
        if (destroyed || closing) {
            onComplete()
            return
        }
        if (!isReady) {
            onComplete()
            return
        }
        closing = true
        val completed = AtomicBoolean(false)
        val finish = Runnable {
            if (completed.compareAndSet(false, true)) {
                closing = false
                onComplete()
            }
        }
        mainHandler.postDelayed(finish, 150)
        webView.evaluateJavascript(ZintroWidgetCommand.Close.toJavaScript()) {
            mainHandler.post(finish)
        }
    }

    /** Releases the WebView. The view is not usable afterwards. */
    fun destroy() {
        if (destroyed) return
        destroyed = true
        closing = false
        widgetAudio.restore()
        pendingCommands.clear()
        val pendingCallbacks = pendingHostCommands.toMap()
        pendingHostCommands.clear()
        pendingCallbacks.values.forEach { callback ->
            callback(
                null,
                ZintroWidgetCommandError(
                    "destroyed",
                    "Widget was closed before the command completed",
                    false,
                    "command",
                ),
            )
        }
        pendingPushPermissionCallback = null
        pendingFileCallback?.onReceiveValue(null)
        pendingFileCallback = null
        clearAudioPermissionTimeout()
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
                pendingAudioPermissionRequest?.deny()
                pendingAudioPermissionRequest = null
                clearAudioPermissionTimeout()
                widgetAudio.activateForVoiceCapture()
                request.grant(arrayOf(PermissionRequest.RESOURCE_AUDIO_CAPTURE))
                return
            }
            // Ask the host for the Android runtime permission, then grant or
            // deny the WebView capture request with the user's answer. Hosts
            // using AndroidX Activity Result register the hook; legacy hosts
            // still receive the forwarded activity permission result.
            beginAudioPermissionRequest(request)
            val audioPermissionRequester = onAudioPermissionRequest
            if (audioPermissionRequester != null) {
                audioPermissionRequester(request)
                return
            }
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
        const val PUSH_PERMISSION_REQUEST = 4_844
        private const val AUDIO_PERMISSION_TIMEOUT_MS = 60_000L

        @JvmStatic
        fun pushPermissionStatus(context: Context): String {
            if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) {
                return "denied"
            }
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
                return "granted"
            }
            val granted = ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
            if (granted) return "granted"
            val activity = context.findActivity()
            if (activity != null && ActivityCompat.shouldShowRequestPermissionRationale(
                    activity,
                    Manifest.permission.POST_NOTIFICATIONS,
                )
            ) {
                return "prompt"
            }
            return "prompt"
        }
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
