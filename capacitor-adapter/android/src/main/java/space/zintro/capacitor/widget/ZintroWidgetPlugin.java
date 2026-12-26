package space.zintro.capacitor.widget;

import android.Manifest;
import android.app.Activity;
import android.app.Dialog;
import android.content.Intent;
import android.graphics.Color;
import android.graphics.drawable.ColorDrawable;
import android.net.Uri;
import android.view.ViewGroup;
import android.view.Window;
import android.view.WindowManager;
import android.webkit.ValueCallback;
import android.webkit.WebChromeClient;

import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;

import com.getcapacitor.JSObject;
import com.getcapacitor.Plugin;
import com.getcapacitor.PluginCall;
import com.getcapacitor.PluginMethod;
import com.getcapacitor.annotation.CapacitorPlugin;

import org.json.JSONArray;
import org.json.JSONObject;

import java.util.HashMap;
import java.util.Iterator;
import java.util.List;
import java.util.Map;

import space.zintro.widget.ZintroWidgetCommand;
import space.zintro.widget.ZintroWidgetCommandError;
import space.zintro.widget.ZintroWidgetConfiguration;
import space.zintro.widget.ZintroWidgetEvent;
import space.zintro.widget.ZintroWidgetSystemBars;
import space.zintro.widget.ZintroWidgetView;

@CapacitorPlugin(name = "ZintroWidget")
public class ZintroWidgetPlugin extends Plugin {

    private Dialog dialog;
    private ZintroWidgetView widgetView;
    private ZintroWidgetConfiguration activeConfiguration;
    private ValueCallback<Uri[]> pendingFileCallback;
    private ActivityResultLauncher<Intent> fileChooserLauncher;
    private ActivityResultLauncher<String[]> audioPermissionLauncher;
    private boolean maximized = false;

    @Override
    public void load() {
        fileChooserLauncher = getActivity().registerForActivityResult(
            new ActivityResultContracts.StartActivityForResult(),
            result -> {
                ValueCallback<Uri[]> callback = pendingFileCallback;
                pendingFileCallback = null;
                if (callback == null) {
                    return;
                }
                Uri[] uris = null;
                if (result.getResultCode() == Activity.RESULT_OK && result.getData() != null) {
                    uris = WebChromeClient.FileChooserParams.parseResult(
                        result.getResultCode(),
                        result.getData()
                    );
                }
                callback.onReceiveValue(uris);
            }
        );
        audioPermissionLauncher = getActivity().registerForActivityResult(
            new ActivityResultContracts.RequestMultiplePermissions(),
            result -> {
                ZintroWidgetView view = widgetView;
                if (view != null) {
                    view.onAudioPermissionResult(
                        Boolean.TRUE.equals(result.get(Manifest.permission.RECORD_AUDIO))
                    );
                }
            }
        );
    }

    @PluginMethod
    public void open(PluginCall call) {
        String publicId = call.getString("publicId");
        if (publicId == null || publicId.trim().isEmpty()) {
            call.reject("publicId is required");
            return;
        }
        try {
            ZintroWidgetConfiguration configuration = new ZintroWidgetConfiguration(
                publicId,
                valueOr(call.getString("widgetOrigin"), ZintroWidgetConfiguration.DEFAULT_WIDGET_ORIGIN),
                blankToNull(call.getString("apiOrigin")),
                valueOr(call.getString("siteOrigin"), ZintroWidgetConfiguration.DEFAULT_SITE_ORIGIN),
                Boolean.TRUE.equals(call.getBoolean("hidePrefill")),
                toStringMap(call.getObject("prefill")),
                call.getString("pagePath"),
                call.getString("themeColor"),
                call.getString("themeColorEnd"),
                call.getString("chatLocale"),
                valueOr(call.getString("panelCorners"), ZintroWidgetConfiguration.PANEL_CORNERS_ROUNDED),
                Boolean.TRUE.equals(call.getBoolean("keepAliveWhenMinimized")),
                Boolean.TRUE.equals(call.getBoolean("monitorIncoming")),
                "capacitor"
            );
            getActivity().runOnUiThread(() -> showWidget(configuration));
            call.resolve();
        } catch (Exception error) {
            call.reject(error.getMessage());
        }
    }

    @PluginMethod
    public void close(PluginCall call) {
        getActivity().runOnUiThread(this::dismissWidget);
        call.resolve();
    }

    @PluginMethod
    public void send(PluginCall call) {
        String type = call.getString("type");
        if (type == null) {
            call.reject("type is required");
            return;
        }
        getActivity().runOnUiThread(() -> {
            ZintroWidgetView view = widgetView;
            if (view == null) {
                call.reject("Widget is not open");
                return;
            }
            switch (type) {
                case "open":
                    view.send(ZintroWidgetCommand.Open.INSTANCE);
                    break;
                case "prefill":
                    view.send(new ZintroWidgetCommand.Prefill(
                        toStringMap(call.getObject("prefill")),
                        call.getString("themeColor"),
                        call.getString("themeColorEnd"),
                        call.getString("pagePath")
                    ));
                    break;
                default:
                    call.reject("Unknown command type: " + type);
                    return;
            }
            call.resolve();
        });
    }

    @PluginMethod
    public void getUnread(PluginCall call) {
        runWithView(call, (view, callback) -> view.getUnread(call.getString("publicId"), callback));
    }

    @PluginMethod
    public void markRead(PluginCall call) {
        runWithView(call, (view, callback) ->
            view.markRead(call.getString("conversationId"), callback)
        );
    }

    @PluginMethod
    public void openConversation(PluginCall call) {
        String conversationId = call.getString("conversationId");
        if (conversationId == null || conversationId.trim().isEmpty()) {
            call.reject("conversationId is required", "INVALID_ARGUMENTS");
            return;
        }
        runWithView(call, (view, callback) -> view.openConversation(
            call.getString("publicId"),
            conversationId,
            call.getString("messageId"),
            false,
            callback
        ), true);
    }

    @PluginMethod
    public void getState(PluginCall call) {
        runWithView(call, (view, callback) -> view.getState(callback));
    }

    @PluginMethod
    public void getPushPermission(PluginCall call) {
        getActivity().runOnUiThread(() -> {
            ZintroWidgetView view = widgetView;
            String status = view != null
                ? view.getPushPermission()
                : ZintroWidgetView.pushPermissionStatus(getActivity());
            JSObject result = new JSObject();
            result.put("status", status);
            call.resolve(result);
        });
    }

    @PluginMethod
    public void requestPushPermission(PluginCall call) {
        getActivity().runOnUiThread(() -> {
            ZintroWidgetView view = widgetView;
            if (view == null) {
                String status = ZintroWidgetView.pushPermissionStatus(getActivity());
                JSObject result = new JSObject();
                result.put("status", status);
                call.resolve(result);
                return;
            }
            view.requestPushPermission(status -> {
                JSObject result = new JSObject();
                result.put("status", status);
                call.resolve(result);
                return kotlin.Unit.INSTANCE;
            });
        });
    }

    @PluginMethod
    public void registerPushToken(PluginCall call) {
        String provider = call.getString("provider");
        String platform = call.getString("platform");
        String token = call.getString("token");
        if (provider == null || platform == null || token == null) {
            call.reject("provider, platform and token are required");
            return;
        }
        runWithView(call, (view, callback) -> view.registerPushToken(
            provider,
            platform,
            token,
            call.getString("environment"),
            call.getString("locale"),
            call.getObject("device"),
            callback
        ));
    }

    @PluginMethod
    public void unregisterPushToken(PluginCall call) {
        String provider = call.getString("provider");
        String token = call.getString("token");
        if (provider == null || token == null) {
            call.reject("provider and token are required");
            return;
        }
        runWithView(call, (view, callback) -> view.unregisterPushToken(
            provider,
            token,
            call.getString("platform"),
            callback
        ));
    }

    @PluginMethod
    public void handleNotificationOpened(PluginCall call) {
        JSObject payload = call.getObject("payload");
        if (payload == null) {
            payload = call.getObject("data");
        }
        if (payload == null) {
            payload = call.getData();
        }
        final JSObject notificationPayload = payload;
        if (notificationPayload == null) {
            call.reject("payload is required");
            return;
        }
        runWithView(call, (view, callback) ->
            view.handleNotificationOpened(notificationPayload, callback),
            true
        );
    }

    private interface ViewCommand {
        void run(ZintroWidgetView view, kotlin.jvm.functions.Function2<JSONObject, ZintroWidgetCommandError, kotlin.Unit> callback);
    }

    private void runWithView(PluginCall call, ViewCommand command) {
        runWithView(call, command, false);
    }

    private void runWithView(PluginCall call, ViewCommand command, boolean restoreIfMinimized) {
        getActivity().runOnUiThread(() -> {
            ZintroWidgetView view = widgetView;
            if (view == null) {
                call.reject("Widget is not open", "NOT_OPEN");
                return;
            }
            if (restoreIfMinimized
                && activeConfiguration != null
                && activeConfiguration.getEffectiveKeepAlive()
                && dialog != null
                && !dialog.isShowing()) {
                restoreWidget();
            }
            kotlin.jvm.functions.Function2<JSONObject, ZintroWidgetCommandError, kotlin.Unit> callback =
                (result, error) -> {
                    getActivity().runOnUiThread(() -> {
                        if (error != null) {
                            call.reject(error.getMessage(), error.getCode());
                            return;
                        }
                        call.resolve(toJSObject(result));
                    });
                    return kotlin.Unit.INSTANCE;
                };
            command.run(view, callback);
        });
    }

    private static JSObject toJSObject(JSONObject object) {
        if (object == null) {
            return new JSObject();
        }
        try {
            return JSObject.fromJSONObject(object);
        } catch (Exception error) {
            return new JSObject();
        }
    }

    @Override
    protected void handleOnActivityResult(int requestCode, int resultCode, Intent data) {
        ZintroWidgetView view = widgetView;
        if (view != null && view.onActivityResult(requestCode, resultCode, data)) {
            return;
        }
        super.handleOnActivityResult(requestCode, resultCode, data);
    }

    @Override
    protected void handleRequestPermissionsResult(
        int requestCode,
        String[] permissions,
        int[] grantResults
    ) {
        ZintroWidgetView view = widgetView;
        if (view != null && view.onRequestPermissionsResult(requestCode, permissions, grantResults)) {
            return;
        }
        super.handleRequestPermissionsResult(requestCode, permissions, grantResults);
    }

    @Override
    protected void handleOnPause() {
        ZintroWidgetView view = widgetView;
        if (view != null) {
            view.setAppForeground(false);
        }
        super.handleOnPause();
    }

    @Override
    protected void handleOnResume() {
        super.handleOnResume();
        ZintroWidgetView view = widgetView;
        if (view != null) {
            view.setAppForeground(true);
        }
    }

    @Override
    protected void handleOnDestroy() {
        dismissWidget();
        super.handleOnDestroy();
    }

    private void showWidget(ZintroWidgetConfiguration configuration) {
        if (widgetView != null && dialog != null && activeConfiguration != null
            && activeConfiguration.getPublicId().equals(configuration.getPublicId())
            && activeConfiguration.getEffectiveKeepAlive()) {
            restoreWidget();
            return;
        }
        dismissWidget();
        maximized = false;

        Dialog next = new Dialog(getActivity(), space.zintro.widget.R.style.Theme_ZintroWidget_Dialog) {
            @Override
            public void cancel() {
                if (configuration.getEffectiveKeepAlive()) {
                    hideWidget();
                    return;
                }
                super.cancel();
            }
        };
        ZintroWidgetView view = new ZintroWidgetView(getActivity());
        view.setApplyImeInsets(true);
        view.setApplySystemBarInsets(true);
        view.setOnEvent(event -> {
            notifyWidgetEvent(event);
            if (event instanceof ZintroWidgetEvent.Minimize) {
                if (configuration.getEffectiveKeepAlive()) {
                    hideWidget();
                } else {
                    dismissWidget();
                }
            }
            return kotlin.Unit.INSTANCE;
        });
        view.setOnFileChooser((ValueCallback<Uri[]> callback, WebChromeClient.FileChooserParams params) -> {
            if (pendingFileCallback != null) {
                pendingFileCallback.onReceiveValue(null);
            }
            pendingFileCallback = callback;
            if (fileChooserLauncher != null) {
                fileChooserLauncher.launch(params.createIntent());
            } else {
                pendingFileCallback = null;
                callback.onReceiveValue(null);
            }
            return kotlin.Unit.INSTANCE;
        });
        view.setOnAudioPermissionRequest(request -> {
            if (audioPermissionLauncher == null) {
                request.deny();
            } else {
                audioPermissionLauncher.launch(new String[] { Manifest.permission.RECORD_AUDIO });
            }
            return kotlin.Unit.INSTANCE;
        });

        next.setContentView(view);
        Window window = next.getWindow();
        if (window != null) {
            window.setLayout(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT);
            window.setBackgroundDrawable(new ColorDrawable(Color.TRANSPARENT));
            ZintroWidgetSystemBars.configure(window);
            window.setSoftInputMode(WindowManager.LayoutParams.SOFT_INPUT_ADJUST_RESIZE);
        }
        // Dialog dismiss listeners fire asynchronously, so only clear the
        // fields if this dialog is still the current one. Always release the
        // dismissed dialog's own WebView after letting the page end any call.
        next.setOnDismissListener(dismissed -> {
            if (widgetView == view) {
                widgetView = null;
                activeConfiguration = null;
                if (dialog == dismissed) {
                    dialog = null;
                }
            }
            view.closeGracefully(() -> {
                view.destroy();
                return kotlin.Unit.INSTANCE;
            });
        });

        next.show();
        dialog = next;
        widgetView = view;
        activeConfiguration = configuration;
        view.requestApplyInsets();
        view.load(configuration);
    }

    private void hideWidget() {
        Dialog current = dialog;
        if (current != null && current.isShowing()) {
            current.hide();
        }
    }

    private void restoreWidget() {
        Dialog current = dialog;
        if (current != null && !current.isShowing()) {
            current.show();
        }
        ZintroWidgetView view = widgetView;
        if (view != null) {
            view.setVisibility(android.view.View.VISIBLE);
            view.restore();
        }
    }

    private void dismissWidget() {
        Dialog current = dialog;
        ZintroWidgetView view = widgetView;
        maximized = false;
        dialog = null;
        widgetView = null;
        activeConfiguration = null;
        if (current != null) {
            current.setOnDismissListener(null);
            current.dismiss();
        }
        if (view != null) {
            view.closeGracefully(() -> {
                view.destroy();
                return kotlin.Unit.INSTANCE;
            });
        }
    }

    private void notifyWidgetEvent(ZintroWidgetEvent event) {
        JSObject named = toJSObject(null);
        Map<String, ?> payload = event.payloadMap();
        for (Map.Entry<String, ?> entry : payload.entrySet()) {
            named.put(entry.getKey(), wrapValue(entry.getValue()));
        }
        if (event instanceof ZintroWidgetEvent.Maximize) {
            maximized = !maximized;
            named.put("expanded", maximized);
        }
        notifyListeners(event.getEventName(), named);

        JSObject legacy = new JSObject();
        if (event instanceof ZintroWidgetEvent.Ready) {
            legacy.put("type", "ready");
        } else if (event instanceof ZintroWidgetEvent.Minimize) {
            legacy.put("type", "minimize");
        } else if (event instanceof ZintroWidgetEvent.Maximize) {
            legacy.put("type", "maximize");
            legacy.put("expanded", maximized);
        } else if (event instanceof ZintroWidgetEvent.ConfigForbidden) {
            legacy.put("type", "configForbidden");
            String publicId = ((ZintroWidgetEvent.ConfigForbidden) event).getPublicId();
            if (publicId != null) {
                legacy.put("publicId", publicId);
            }
        } else {
            return;
        }
        notifyListeners("widgetEvent", legacy);
    }

    private static Object wrapValue(Object value) {
        if (value == null) {
            return JSONObject.NULL;
        }
        if (value instanceof Map<?, ?> map) {
            JSObject object = new JSObject();
            for (Map.Entry<?, ?> entry : map.entrySet()) {
                object.put(String.valueOf(entry.getKey()), wrapValue(entry.getValue()));
            }
            return object;
        }
        if (value instanceof List<?> list) {
            JSONArray array = new JSONArray();
            for (Object item : list) {
                array.put(wrapValue(item));
            }
            return array;
        }
        return value;
    }

    private static String valueOr(String value, String fallback) {
        return value == null || value.trim().isEmpty() ? fallback : value.trim();
    }

    private static String blankToNull(String value) {
        return value == null || value.trim().isEmpty() ? null : value.trim();
    }

    private static Map<String, String> toStringMap(JSObject object) {
        Map<String, String> result = new HashMap<>();
        if (object == null) {
            return result;
        }
        Iterator<String> keys = object.keys();
        while (keys.hasNext()) {
            String key = keys.next();
            Object value = object.opt(key);
            if (value instanceof String) {
                result.put(key, (String) value);
            }
        }
        return result;
    }
}
