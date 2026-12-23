# Widget host protocol

The web widget and its host exchange `postMessage` objects. The native SDK
implements exactly this contract.

## Widget to host

The widget posts these to `window.parent`:

| `type` | Extra fields | Meaning |
| --- | --- | --- |
| `zintro-widget-ready` | - | panel mounted; host may send prefill and open |
| `zintro-widget-minimize` | - | visitor asked to minimize/close |
| `zintro-widget-maximize` | - | visitor asked to expand/collapse |
| `zintro-widget-config-forbidden` | `publicId` | tenant config rejected this origin |

The host reacts as the browser embed does: on `ready` it sends prefill then
`open`; `minimize` closes the panel; `maximize` toggles the expanded
presentation.

## Host to widget

The host dispatches a `MessageEvent` to the widget page:

| `type` | Extra fields | Meaning |
| --- | --- | --- |
| `zintro-widget-open` | - | open the panel/resume a conversation |
| `zintro-widget-prefill` | `prefill`, `themeColor`, `themeColorEnd`, `pagePath` | visitor identity and page context |

The widget only accepts a host message when `event.source === window.parent`
and, when an `origin` query value is present, `event.origin` equals it. The
native shim preserves both checks: it dispatches with `source: window.parent`
and `origin` equal to the `origin` query value the SDK put in the URL.

## URL contract

- `origin`: `siteOrigin` from the configuration; defaults to `https://localhost`
  (Capacitor iOS uses `capacitor://localhost`), both allow-listed by the API.
  Omitted only if the host explicitly passes an empty string, which the API
  rejects for tenant configs that do not list `""`.
- `api_origin`: the resolved API origin; `https://api.zintro.space` when the
  widget host is `zintro.space` or `www.zintro.space`, otherwise the widget
  origin unless `apiOrigin` is set.
- `hide_prefill`: `1` or `0`. This only hides supplied fields in the panel;
  the host still sends the prefill values so they are stored and submitted.
- `chat_locale`: optional preferred visitor chat language (e.g. `es`, `fr-CA`).
  The widget validates it against the tenant's enabled languages and uses it as
  the initial CIYL conversation language; the visitor can still change it in
  the widget language picker.

## Native embedded detection

Because the native WebView loads the widget as a top-level document,
`window.parent === window`. The SDK's document-start shim sets
`window.__zintroNativeBridgeInstalled = true`, and `WidgetView.vue` treats that
marker as embedded so it posts host-bound events (and does not rely on the
iframe `window.parent !== window` check). Inbound messages still require
`event.source === window.parent` and the `origin` check above.

## Native shim

At document start the SDK installs `window.__zintroNativeBridgeInstalled` and:

- forwards only the four widget-to-host types (with a length-capped
  `publicId`),
- exposes `window.__zintroNativeReceive(payload)` for host commands,
- exposes `window.__zintroNativeEmit(data)` so the page can send allow-listed
  host notices (ready/minimize/maximize/config-forbidden) directly native,
- locks the native WebView viewport zoom (`maximum-scale=1`,
  `user-scalable=no`, `touch-action: pan-x pan-y`),
- is idempotent, so a second injection cannot double-forward.

The iOS and Android copies of the shim are intentionally duplicated (there is
no shared JavaScript build step); both are covered by unit tests that assert
the same markers and allow-list.
