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
          var legacyTypes = {
            'zintro-widget-ready': true,
            'zintro-widget-minimize': true,
            'zintro-widget-maximize': true,
            'zintro-widget-config-forbidden': true
          };
          var eventNames = {
            'ready': true,
            'open': true,
            'minimize': true,
            'close': true,
            'maximize': true,
            'visibilityChanged': true,
            'configLoaded': true,
            'configChanged': true,
            'configForbidden': true,
            'messageReceived': true,
            'unreadChanged': true,
            'typingChanged': true,
            'conversationUpdated': true,
            'call': true,
            'externalLink': true,
            'sessionChanged': true,
            'connectionStateChanged': true,
            'error': true,
            'pushPermissionChanged': true,
            'pushTokenChanged': true,
            'notificationOpened': true
          };
          var MAX_PAYLOAD_DEPTH = 4;
          var MAX_PAYLOAD_KEYS = 40;
          var MAX_STRING_LENGTH = 4000;
          var MAX_ARRAY_LENGTH = 50;
          var MAX_ID_LENGTH = 120;
          var MAX_PUBLIC_ID_LENGTH = 200;
          function sanitizeValue(value, depth) {
            if (typeof value === 'string') { return value.slice(0, MAX_STRING_LENGTH); }
            if (typeof value === 'number') { return isFinite(value) ? value : null; }
            if (typeof value === 'boolean' || value === null) { return value; }
            if (depth >= MAX_PAYLOAD_DEPTH) { return null; }
            if (Array.isArray(value)) {
              var items = [];
              for (var i = 0; i < value.length && i < MAX_ARRAY_LENGTH; i += 1) {
                items.push(sanitizeValue(value[i], depth + 1));
              }
              return items;
            }
            if (typeof value === 'object') {
              var out = {};
              var keys = Object.keys(value);
              for (var k = 0; k < keys.length && k < MAX_PAYLOAD_KEYS; k += 1) {
                out[String(keys[k]).slice(0, 120)] = sanitizeValue(value[keys[k]], depth + 1);
              }
              return out;
            }
            return null;
          }
          function sanitizePayload(payload) {
            if (!payload || typeof payload !== 'object' || Array.isArray(payload)) { return {}; }
            var safe = sanitizeValue(payload, 0);
            if (!safe || typeof safe !== 'object' || Array.isArray(safe)) { return {}; }
            return safe;
          }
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
            if (legacyTypes[data.type]) {
              var payload = { kind: 'widget', data: { type: data.type } };
              if (typeof data.publicId === 'string' && data.publicId.length > 0) {
                payload.data.publicId = data.publicId.slice(0, MAX_PUBLIC_ID_LENGTH);
              }
              post(payload);
              return;
            }
            if (data.type === 'zintro-widget-event') {
              if (typeof data.event !== 'string' || !eventNames[data.event]) { return; }
              post({
                kind: 'widget',
                data: {
                  type: 'zintro-widget-event',
                  event: data.event,
                  payload: sanitizePayload(data.payload),
                  version: 1
                }
              });
              return;
            }
            if (data.type === 'zintro-widget-command-result') {
              if (typeof data.id !== 'string' || data.id.length === 0 || data.id.length > MAX_ID_LENGTH) { return; }
              if (typeof data.ok !== 'boolean') { return; }
              if (data.ok) {
                post({
                  kind: 'widget',
                  data: {
                    type: 'zintro-widget-command-result',
                    id: data.id,
                    ok: true,
                    result: sanitizeValue(data.result, 0)
                  }
                });
                return;
              }
              var error = data.error && typeof data.error === 'object' && !Array.isArray(data.error) ? data.error : {};
              post({
                kind: 'widget',
                data: {
                  type: 'zintro-widget-command-result',
                  id: data.id,
                  ok: false,
                  error: {
                    code: typeof error.code === 'string' ? error.code.slice(0, 80) : 'widget_error',
                    message: typeof error.message === 'string' ? error.message.slice(0, 500) : 'Widget command failed',
                    retryable: error.retryable === true,
                    scope: typeof error.scope === 'string' ? error.scope.slice(0, 60) : 'widget'
                  }
                }
              });
              return;
            }
          }
          function isAllowedType(type) {
            return !!legacyTypes[type] || type === 'zintro-widget-event' || type === 'zintro-widget-command-result';
          }
          window.__zintroNativeEmit = emitWidgetMessage;
          window.addEventListener('message', function (event) {
            var data = event.data;
            if (!data || typeof data !== 'object' || typeof data.type !== 'string') { return; }
            if (!isAllowedType(data.type)) { return; }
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
