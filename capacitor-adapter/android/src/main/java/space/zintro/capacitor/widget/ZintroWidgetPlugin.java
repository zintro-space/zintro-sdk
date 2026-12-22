package space.zintro.capacitor.widget;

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

import java.util.HashMap;
import java.util.Iterator;
import java.util.Map;

import space.zintro.widget.ZintroWidgetCommand;
import space.zintro.widget.ZintroWidgetConfiguration;
import space.zintro.widget.ZintroWidgetEvent;
import space.zintro.widget.ZintroWidgetSystemBars;
import space.zintro.widget.ZintroWidgetView;

@CapacitorPlugin(name = "ZintroWidget")
public class ZintroWidgetPlugin extends Plugin {

    private Dialog dialog;
    private ZintroWidgetView widgetView;
    private ValueCallback<Uri[]> pendingFileCallback;
    private ActivityResultLauncher<Intent> fileChooserLauncher;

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
                valueOr(call.getString("panelCorners"), ZintroWidgetConfiguration.PANEL_CORNERS_ROUNDED)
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

    private void showWidget(ZintroWidgetConfiguration configuration) {
        dismissWidget();

        Dialog next = new Dialog(getActivity(), space.zintro.widget.R.style.Theme_ZintroWidget_Dialog);
        ZintroWidgetView view = new ZintroWidgetView(getActivity());
        view.setApplyImeInsets(true);
        view.setApplySystemBarInsets(true);
        view.setOnEvent(event -> {
            notifyWidgetEvent(event);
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
        // dismissed dialog's own WebView.
        next.setOnDismissListener(dismissed -> {
            view.destroy();
            if (widgetView == view) {
                widgetView = null;
                if (dialog == dismissed) {
                    dialog = null;
                }
            }
        });

        next.show();
        dialog = next;
        widgetView = view;
        view.requestApplyInsets();
        view.load(configuration);
    }

    private void dismissWidget() {
        Dialog current = dialog;
        dialog = null;
        if (current != null) {
            current.dismiss();
        }
    }

    private void notifyWidgetEvent(ZintroWidgetEvent event) {
        JSObject data = new JSObject();
        if (event instanceof ZintroWidgetEvent.Ready) {
            data.put("type", "ready");
        } else if (event instanceof ZintroWidgetEvent.Minimize) {
            data.put("type", "minimize");
            dismissWidget();
        } else if (event instanceof ZintroWidgetEvent.Maximize) {
            data.put("type", "maximize");
        } else if (event instanceof ZintroWidgetEvent.ConfigForbidden) {
            data.put("type", "configForbidden");
            String publicId = ((ZintroWidgetEvent.ConfigForbidden) event).getPublicId();
            if (publicId != null) {
                data.put("publicId", publicId);
            }
        }
        notifyListeners("widgetEvent", data);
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
