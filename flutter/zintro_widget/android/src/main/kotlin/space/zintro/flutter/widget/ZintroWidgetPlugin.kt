package space.zintro.flutter.widget

import android.app.Activity
import android.app.Application
import android.app.Dialog
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.ViewGroup
import android.view.WindowManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import space.zintro.widget.ZintroWidgetCommand
import space.zintro.widget.ZintroWidgetCommandError
import space.zintro.widget.ZintroWidgetConfiguration
import space.zintro.widget.ZintroWidgetEvent
import space.zintro.widget.ZintroWidgetSystemBars
import space.zintro.widget.ZintroWidgetView

class ZintroWidgetPlugin :
    FlutterPlugin,
    MethodChannel.MethodCallHandler,
    EventChannel.StreamHandler,
    ActivityAware {

    private lateinit var methodChannel: MethodChannel
    private lateinit var eventChannel: EventChannel
    private var activity: Activity? = null
    private var eventSink: EventChannel.EventSink? = null
    private var dialog: Dialog? = null
    private var widgetView: ZintroWidgetView? = null
    private var activeConfiguration: ZintroWidgetConfiguration? = null
    private var hostActivity: Activity? = null
    private var lifecycleCallbacks: Application.ActivityLifecycleCallbacks? = null
    private var maximized: Boolean = false

    private val mainHandler = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel = MethodChannel(binding.binaryMessenger, "zintro_widget")
        methodChannel.setMethodCallHandler(this)
        eventChannel = EventChannel(binding.binaryMessenger, "zintro_widget/events")
        eventChannel.setStreamHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
        hostActivity = binding.activity
        val callbacks = object : Application.ActivityLifecycleCallbacks {
            override fun onActivityResumed(activity: Activity) {
                if (activity === hostActivity) widgetView?.setAppForeground(true)
            }

            override fun onActivityPaused(activity: Activity) {
                if (activity === hostActivity) widgetView?.setAppForeground(false)
            }

            override fun onActivityCreated(activity: Activity, savedInstanceState: android.os.Bundle?) = Unit
            override fun onActivityStarted(activity: Activity) = Unit
            override fun onActivityStopped(activity: Activity) = Unit
            override fun onActivitySaveInstanceState(activity: Activity, outState: android.os.Bundle) = Unit
            override fun onActivityDestroyed(activity: Activity) = Unit
        }
        lifecycleCallbacks = callbacks
        binding.activity.application.registerActivityLifecycleCallbacks(callbacks)
        binding.addActivityResultListener { requestCode, resultCode, data ->
            widgetView?.onActivityResult(requestCode, resultCode, data) == true
        }
        binding.addRequestPermissionsResultListener { requestCode, permissions, grantResults ->
            widgetView?.onRequestPermissionsResult(requestCode, permissions, grantResults) == true
        }
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        onAttachedToActivity(binding)
    }

    override fun onDetachedFromActivity() {
        detachActivity()
    }

    override fun onDetachedFromActivityForConfigChanges() {
        detachActivity()
    }

    private fun detachActivity() {
        val callbacks = lifecycleCallbacks
        val host = hostActivity
        if (callbacks != null && host != null) {
            host.application.unregisterActivityLifecycleCallbacks(callbacks)
        }
        lifecycleCallbacks = null
        hostActivity = null
        dismissWidget()
        activity = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "open" -> open(call, result)
            "close" -> {
                dismissWidget()
                result.success(null)
            }
            "send" -> send(call, result)
            "getUnread" -> {
                val arguments = call.arguments as? Map<*, *>
                withView(result) { view, callback ->
                    view.getUnread(arguments?.get("publicId") as? String, callback)
                }
            }
            "markRead" -> {
                val arguments = call.arguments as? Map<*, *>
                withView(result) { view, callback ->
                    view.markRead(arguments?.get("conversationId") as? String, callback)
                }
            }
            "openConversation" -> openConversation(call, result)
            "getState" -> withView(result) { view, callback -> view.getState(callback) }
            "requestPushPermission" -> requestPushPermission(result)
            "getPushPermission" -> getPushPermission(result)
            "registerPushToken" -> registerPushToken(call, result)
            "unregisterPushToken" -> unregisterPushToken(call, result)
            "handleNotificationOpened" -> handleNotificationOpened(call, result)
            else -> result.notImplemented()
        }
    }

    private fun open(call: MethodCall, result: MethodChannel.Result) {
        val arguments = call.arguments as? Map<*, *>
        val publicId = arguments?.get("publicId") as? String
        if (publicId.isNullOrBlank()) {
            result.error("bad-arguments", "publicId is required", null)
            return
        }
        val host = activity
        if (host == null) {
            result.error("no-activity", "The Flutter activity is not attached", null)
            return
        }
        val prefill = (arguments?.get("prefill") as? Map<*, *>)?.entries
            ?.mapNotNull { entry ->
                val key = entry.key as? String
                val value = entry.value as? String
                if (key != null && value != null) key to value else null
            }
            ?.toMap()
            .orEmpty()
        val configuration = try {
            ZintroWidgetConfiguration(
                publicId = publicId,
                widgetOrigin = (arguments["widgetOrigin"] as? String)
                    ?: ZintroWidgetConfiguration.DEFAULT_WIDGET_ORIGIN,
                apiOrigin = (arguments["apiOrigin"] as? String)?.takeIf { it.isNotBlank() },
                siteOrigin = (arguments["siteOrigin"] as? String)?.takeIf { it.isNotBlank() }
                    ?: ZintroWidgetConfiguration.DEFAULT_SITE_ORIGIN,
                hidePrefill = arguments["hidePrefill"] as? Boolean ?: false,
                prefill = prefill,
                pagePath = arguments["pagePath"] as? String,
                themeColor = arguments["themeColor"] as? String,
                themeColorEnd = arguments["themeColorEnd"] as? String,
                chatLocale = arguments["chatLocale"] as? String,
                panelCorners = arguments["panelCorners"] as? String
                    ?: ZintroWidgetConfiguration.PANEL_CORNERS_ROUNDED,
                keepAliveWhenMinimized = arguments["keepAliveWhenMinimized"] as? Boolean ?: false,
                monitorIncoming = arguments["monitorIncoming"] as? Boolean ?: false,
                sdk = "flutter",
            )
        } catch (error: Exception) {
            result.error("bad-configuration", error.message, null)
            return
        }
        mainHandler.post {
            showWidget(host, configuration)
            result.success(null)
        }
    }

    private fun send(call: MethodCall, result: MethodChannel.Result) {
        val arguments = call.arguments as? Map<*, *>
        val view = widgetView
        if (view == null) {
            result.error("not-open", "Widget is not open", null)
            return
        }
        when (arguments?.get("type") as? String) {
            "open" -> view.send(ZintroWidgetCommand.Open)
            "prefill" -> {
                val prefill = (arguments?.get("prefill") as? Map<*, *>)?.entries
                    ?.mapNotNull { entry ->
                        val key = entry.key as? String
                        val value = entry.value as? String
                        if (key != null && value != null) key to value else null
                    }
                    ?.toMap()
                    .orEmpty()
                view.send(
                    ZintroWidgetCommand.Prefill(
                        prefill = prefill,
                        themeColor = arguments["themeColor"] as? String,
                        themeColorEnd = arguments["themeColorEnd"] as? String,
                        pagePath = arguments["pagePath"] as? String,
                    ),
                )
            }
            else -> {
                result.error("bad-arguments", "Unknown command type", null)
                return
            }
        }
        result.success(null)
    }

    private fun openConversation(call: MethodCall, result: MethodChannel.Result) {
        val arguments = call.arguments as? Map<*, *>
        val conversationId = arguments?.get("conversationId") as? String
        if (conversationId.isNullOrBlank()) {
            result.error("bad-arguments", "conversationId is required", null)
            return
        }
        withView(result, restoreIfMinimized = true) { view, callback ->
            view.openConversation(
                publicId = arguments?.get("publicId") as? String,
                conversationId = conversationId,
                messageId = arguments?.get("messageId") as? String,
                notificationOpened = false,
                callback = callback,
            )
        }
    }

    private fun requestPushPermission(result: MethodChannel.Result) {
        val view = widgetView
        if (view == null) {
            val host = activity
            val status = if (host != null) {
                ZintroWidgetView.pushPermissionStatus(host)
            } else {
                "unsupported"
            }
            result.success(mapOf("status" to status))
            return
        }
        view.requestPushPermission { status ->
            mainHandler.post { result.success(mapOf("status" to status)) }
        }
    }

    private fun getPushPermission(result: MethodChannel.Result) {
        val view = widgetView
        val status = when {
            view != null -> view.getPushPermission()
            activity != null -> ZintroWidgetView.pushPermissionStatus(activity!!)
            else -> "unsupported"
        }
        result.success(mapOf("status" to status))
    }

    private fun registerPushToken(call: MethodCall, result: MethodChannel.Result) {
        val arguments = call.arguments as? Map<*, *>
        val provider = arguments?.get("provider") as? String
        val platform = arguments?.get("platform") as? String
        val token = arguments?.get("token") as? String
        if (provider == null || platform == null || token == null) {
            result.error("bad-arguments", "provider, platform and token are required", null)
            return
        }
        val device = (arguments?.get("device") as? Map<*, *>)?.let(::toJsonObject)
        withView(result) { view, callback ->
            view.registerPushToken(
                provider = provider,
                platform = platform,
                token = token,
                environment = arguments?.get("environment") as? String,
                locale = arguments?.get("locale") as? String,
                device = device,
                callback = callback,
            )
        }
    }

    private fun unregisterPushToken(call: MethodCall, result: MethodChannel.Result) {
        val arguments = call.arguments as? Map<*, *>
        val provider = arguments?.get("provider") as? String
        val token = arguments?.get("token") as? String
        if (provider == null || token == null) {
            result.error("bad-arguments", "provider and token are required", null)
            return
        }
        withView(result) { view, callback ->
            view.unregisterPushToken(
                provider = provider,
                token = token,
                platform = arguments?.get("platform") as? String,
                callback = callback,
            )
        }
    }

    private fun handleNotificationOpened(call: MethodCall, result: MethodChannel.Result) {
        val arguments = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
        val nested = arguments["payload"] as? Map<*, *>
        val raw = if (nested != null) {
            buildMap<String, Any?> {
                arguments.forEach { (key, value) ->
                    if (key is String) put(key, value)
                }
                nested.forEach { (key, value) ->
                    if (key is String && value != null) put(key, value)
                }
                remove("payload")
            }
        } else {
            arguments
        }
        val payload = toJsonObject(raw)
        withView(result, restoreIfMinimized = true) { view, callback ->
            view.handleNotificationOpened(payload, callback)
        }
    }

    private fun withView(
        result: MethodChannel.Result,
        restoreIfMinimized: Boolean = false,
        block: (ZintroWidgetView, (JSONObject?, ZintroWidgetCommandError?) -> Unit) -> Unit,
    ) {
        runOnMain {
            val view = widgetView
            if (view == null) {
                result.error("not-open", "Widget is not open", null)
                return@runOnMain
            }
            if (restoreIfMinimized &&
                activeConfiguration?.effectiveKeepAlive == true &&
                dialog?.isShowing != true
            ) {
                restoreWidget()
            }
            block(view) { payload, error ->
                mainHandler.post {
                    if (error != null) {
                        result.error(error.code, error.message, null)
                    } else {
                        result.success(jsonToDart(payload))
                    }
                }
            }
        }
    }

    private fun runOnMain(action: () -> Unit) {
        if (Looper.myLooper() == Looper.getMainLooper()) {
            action()
        } else {
            mainHandler.post { action() }
        }
    }

    private fun showWidget(activity: Activity, configuration: ZintroWidgetConfiguration) {
        if (widgetView != null && dialog != null && activeConfiguration != null &&
            activeConfiguration?.publicId == configuration.publicId &&
            activeConfiguration?.effectiveKeepAlive == true
        ) {
            restoreWidget()
            return
        }
        dismissWidget()
        maximized = false
        val next = object : Dialog(activity, space.zintro.widget.R.style.Theme_ZintroWidget_Dialog) {
            override fun cancel() {
                if (configuration.effectiveKeepAlive) {
                    hideWidget()
                    return
                }
                super.cancel()
            }
        }
        val view = ZintroWidgetView(activity).apply {
            applyImeInsets = true
            applySystemBarInsets = true
            onEvent = { event -> forward(event) }
        }
        next.setContentView(view)
        next.window?.apply {
            setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT)
            setBackgroundDrawable(ColorDrawable(Color.TRANSPARENT))
            ZintroWidgetSystemBars.configure(this)
            setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE)
        }
        // Dialog dismiss listeners fire asynchronously, so only clear the
        // fields if this dialog is still the current one. Always release the
        // dismissed dialog's own WebView after letting the page end any call.
        next.setOnDismissListener {
            if (widgetView === view) {
                widgetView = null
                activeConfiguration = null
                if (dialog === next) {
                    dialog = null
                }
            }
            view.closeGracefully { view.destroy() }
        }
        next.show()
        dialog = next
        widgetView = view
        activeConfiguration = configuration
        view.requestApplyInsets()
        view.load(configuration)
    }

    private fun hideWidget() {
        val current = dialog
        if (current != null && current.isShowing) {
            current.hide()
        }
    }

    private fun restoreWidget() {
        val current = dialog
        if (current != null && !current.isShowing) {
            current.show()
        }
        widgetView?.let { view ->
            view.visibility = View.VISIBLE
            view.restore()
        }
    }

    private fun dismissWidget() {
        val current = dialog
        val view = widgetView
        maximized = false
        dialog = null
        widgetView = null
        activeConfiguration = null
        if (current != null) {
            current.setOnDismissListener(null)
            current.dismiss()
        }
        view?.closeGracefully { view.destroy() }
    }

    private fun forward(event: ZintroWidgetEvent) {
        val payload: Map<String, Any?> = when (event) {
            ZintroWidgetEvent.Ready -> mapOf("type" to "ready")
            ZintroWidgetEvent.Minimize -> {
                if (activeConfiguration?.effectiveKeepAlive == true) {
                    hideWidget()
                } else {
                    dismissWidget()
                }
                mapOf("type" to "minimize")
            }
            ZintroWidgetEvent.Maximize -> {
                maximized = !maximized
                mapOf("type" to "maximize", "expanded" to maximized)
            }
            is ZintroWidgetEvent.ConfigForbidden -> buildMap {
                put("type", "configForbidden")
                event.publicId?.let { put("publicId", it) }
            }
            else -> mapOf(
                "event" to event.eventName,
                "payload" to event.payloadMap(),
            )
        }
        mainHandler.post { eventSink?.success(payload) }
    }

    private fun jsonToDart(value: Any?): Any? = when (value) {
        null, JSONObject.NULL -> null
        is JSONObject -> buildMap {
            val keys = value.keys()
            while (keys.hasNext()) {
                val key = keys.next()
                put(key, jsonToDart(value.opt(key)))
            }
        }
        is JSONArray -> (0 until value.length()).map { index ->
            jsonToDart(value.opt(index))
        }
        else -> value
    }

    private fun toJsonObject(map: Map<*, *>): JSONObject = JSONObject().apply {
        for ((key, value) in map) {
            if (key is String) {
                put(key, toJsonValue(value))
            }
        }
    }

    private fun toJsonValue(value: Any?): Any = when (value) {
        null -> JSONObject.NULL
        is Map<*, *> -> toJsonObject(value)
        is List<*> -> JSONArray().apply {
            for (entry in value) put(toJsonValue(entry))
        }
        is Boolean, is Number, is String -> value
        else -> value.toString()
    }

    // MARK: - EventChannel.StreamHandler

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }
}
