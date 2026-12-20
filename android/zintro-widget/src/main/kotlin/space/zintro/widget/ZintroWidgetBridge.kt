package space.zintro.widget

/**
 * The document-start shim shared by the iOS and Android hosts.
 *
 * It keeps the widget's existing `postMessage` contract:
 * - widget to host: forward an allow-list of message types to native,
 * - host to widget: dispatch a `MessageEvent` whose `source` is
 *   `window.parent` and whose `origin` is the `origin` query value, so the
 *   widget's own origin check is preserved rather than bypassed.
 *
 * Kept in sync with the Swift copy in `ZintroWidgetBridgeScript.swift`;
 * `scripts/check-bridge-parity.mjs` compares the two.
 */
object ZintroWidgetBridge {
    /** Name registered with WKUserContentController and WebViewCompat. */
    const val MESSAGE_HANDLER_NAME = "zintroWidget"

    const val SCRIPT_VERSION = "1.0.0"

    val documentStartScript: String = """
        (function () {
          if (window.__zintroNativeBridgeInstalled) { return; }
          window.__zintroNativeBridgeInstalled = true;
          var forwarded = {
            'zintro-widget-ready': true,
            'zintro-widget-minimize': true,
            'zintro-widget-maximize': true,
            'zintro-widget-config-forbidden': true
          };
          function post(payload) {
            try {
              var handler = window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.zintroWidget;
              if (handler) { handler.postMessage(payload); return; }
              if (window.zintroWidget && typeof window.zintroWidget.postMessage === 'function') {
                window.zintroWidget.postMessage(JSON.stringify(payload)); return;
              }
              if (window.ZintroWidgetAndroid && typeof window.ZintroWidgetAndroid.postMessage === 'function') {
                window.ZintroWidgetAndroid.postMessage(JSON.stringify(payload)); return;
              }
            } catch (error) {}
          }
          function siteOrigin() {
            try { return new URLSearchParams(window.location.search).get('origin') || ''; }
            catch (error) { return ''; }
          }
          window.addEventListener('message', function (event) {
            var data = event.data;
            if (!data || typeof data !== 'object' || typeof data.type !== 'string') { return; }
            if (!forwarded[data.type]) { return; }
            if (event.source !== window.parent && event.source !== window) { return; }
            var payload = { kind: 'widget', data: { type: data.type } };
            if (typeof data.publicId === 'string' && data.publicId.length > 0) {
              payload.data.publicId = data.publicId.slice(0, 200);
            }
            post(payload);
          }, true);
          window.__zintroNativeReceive = function (payload) {
            var data = payload;
            if (typeof payload === 'string') {
              try { data = JSON.parse(payload); } catch (error) { return; }
            }
            if (!data || typeof data !== 'object' || typeof data.type !== 'string') { return; }
            try {
              window.dispatchEvent(new MessageEvent('message', {
                data: data,
                origin: siteOrigin(),
                source: window.parent
              }));
            } catch (error) {}
          };
        })();
    """.trimIndent()
}
