package space.zintro.flutter.widget

import android.app.Activity
import android.app.Dialog
import android.graphics.Color
import android.graphics.drawable.ColorDrawable
import android.os.Handler
import android.os.Looper
import android.view.ViewGroup
import android.view.WindowManager
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import space.zintro.widget.ZintroWidgetCommand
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
        dismissWidget()
        activity = null
    }

    override fun onDetachedFromActivityForConfigChanges() {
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

    private fun showWidget(activity: Activity, configuration: ZintroWidgetConfiguration) {
        dismissWidget()
        val next = Dialog(activity, space.zintro.widget.R.style.Theme_ZintroWidget_Dialog)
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
        // dismissed dialog's own WebView.
        next.setOnDismissListener {
            view.destroy()
            if (widgetView === view) {
                widgetView = null
                if (dialog === next) {
                    dialog = null
                }
            }
        }
        next.show()
        dialog = next
        widgetView = view
        view.requestApplyInsets()
        view.load(configuration)
    }

    private fun dismissWidget() {
        val current = dialog
        dialog = null
        current?.dismiss()
    }

    private fun forward(event: ZintroWidgetEvent) {
        val payload = when (event) {
            ZintroWidgetEvent.Ready -> mapOf("type" to "ready")
            ZintroWidgetEvent.Minimize -> {
                dismissWidget()
                mapOf("type" to "minimize")
            }
            ZintroWidgetEvent.Maximize -> mapOf("type" to "maximize")
            is ZintroWidgetEvent.ConfigForbidden -> buildMap {
                put("type", "configForbidden")
                event.publicId?.let { put("publicId", it) }
            }
            else -> mapOf("type" to "unknown")
        }
        mainHandler.post { eventSink?.success(payload) }
    }

    // MARK: - EventChannel.StreamHandler

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }
}
