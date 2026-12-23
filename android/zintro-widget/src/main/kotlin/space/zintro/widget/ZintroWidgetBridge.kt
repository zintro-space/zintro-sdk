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
          function lockZoom() {
            try {
              var root = document.head || document.documentElement;
              if (!root) {
                document.addEventListener('DOMContentLoaded', lockZoom, { once: true });
                return;
              }
              var style = document.createElement('style');
              style.textContent = 'html, body, * { touch-action: pan-x pan-y !important; -webkit-text-size-adjust: 100% !important; text-size-adjust: 100% !important; }';
              root.appendChild(style);
              var enforceViewport = function () {
                try {
                  var metas = document.querySelectorAll('meta[name="viewport"]');
                  if (metas.length === 0) {
                    var created = document.createElement('meta');
                    created.setAttribute('name', 'viewport');
                    created.setAttribute('content', 'width=device-width, initial-scale=1.0, viewport-fit=cover');
                    (document.head || document.documentElement).appendChild(created);
                    metas = [created];
                  }
                  for (var index = 0; index < metas.length; index += 1) {
                    var meta = metas[index];
                    var content = meta.getAttribute('content') || 'width=device-width, initial-scale=1.0, viewport-fit=cover';
                    var hasMaximum = /(?:^|,)\s*maximum-scale\s*=\s*1(?:\.0+)?\s*(?:,|$)/i.test(content);
                    var hasNoScale = /(?:^|,)\s*user-scalable\s*=\s*no\s*(?:,|$)/i.test(content);
                    if (hasMaximum && hasNoScale) { continue; }
                    var base = content
                      .replace(/(?:^|,)\s*maximum-scale\s*=\s*[^,]*/ig, '')
                      .replace(/(?:^|,)\s*user-scalable\s*=\s*[^,]*/ig, '')
                      .replace(/^,\s*/, '');
                    meta.setAttribute('content', (base ? base + ', ' : '') + 'maximum-scale=1, user-scalable=no');
                  }
                } catch (error) {}
              };
              enforceViewport();
              if (document.readyState === 'loading') {
                document.addEventListener('DOMContentLoaded', enforceViewport, { once: true });
                window.addEventListener('load', enforceViewport, { once: true });
              }
            } catch (error) {}
          }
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
          function emitWidgetMessage(data) {
            if (!data || typeof data !== 'object' || typeof data.type !== 'string') { return; }
            if (!forwarded[data.type]) { return; }
            var payload = { kind: 'widget', data: { type: data.type } };
            if (typeof data.publicId === 'string' && data.publicId.length > 0) {
              payload.data.publicId = data.publicId.slice(0, 200);
            }
            post(payload);
          }
          window.__zintroNativeEmit = emitWidgetMessage;
          window.addEventListener('message', function (event) {
            var data = event.data;
            if (!data || typeof data !== 'object' || typeof data.type !== 'string') { return; }
            if (!forwarded[data.type]) { return; }
            if (event.source !== window.parent && event.source !== window) { return; }
            emitWidgetMessage(data);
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
          lockZoom();
        })();
    """.trimIndent()
}
