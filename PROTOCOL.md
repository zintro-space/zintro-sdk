# Widget host protocol

The web widget and its host exchange `postMessage` objects. The native SDKs
and the browser embed loader implement this contract. Legacy notices stay
unchanged; catalog events and host commands use versioned envelopes with
strict allow-lists and size bounds.

## Widget to host

### Legacy notices (unchanged)

The widget still posts these four messages to the host:

| `type` | Extra fields | Meaning |
| --- | --- | --- |
| `zintro-widget-ready` | - | panel mounted; host may send prefill and open |
| `zintro-widget-minimize` | - | visitor asked to minimize/close |
| `zintro-widget-maximize` | `expanded` (when known on native listeners) | visitor asked to expand/collapse |
| `zintro-widget-config-forbidden` | `publicId` | tenant config rejected this origin |

The host reacts as the browser embed does: on `ready` it sends prefill then
`open`; `minimize` closes the panel; `maximize` toggles the expanded
presentation.

Legacy `widgetEvent` listeners (`window.ZinBot.on('widgetEvent', ...)` and
`ZintroWidget.addListener('widgetEvent', ...)`) receive only these four
events in their original `{ type, publicId? }` shape.

### Catalog events

Every other event travels in one versioned envelope:

```json
{
  "type": "zintro-widget-event",
  "event": "unreadChanged",
  "payload": { "totalUnreadCount": 2 },
  "version": 1
}
```

Named listeners receive the `event` name and its `payload` only. The full
catalog is also emitted for the legacy four names (`ready`, `minimize`,
`maximize`, `configForbidden`) so hosts can use one listener API.

| Event | Payload | Meaning |
| --- | --- | --- |
| `ready` | - | panel mounted and ready for prefill/open |
| `open` | `reason`, `conversationId` | panel opened |
| `minimize` | - | visitor minimized/closed the panel |
| `close` | `reason` | panel closed |
| `maximize` | `expanded` | expanded state toggled |
| `visibilityChanged` | `visible`, `panelVisible`, `minimized`, `documentVisible`, `appForeground` | widget/panel visibility and page foreground |
| `configLoaded` | `publicId`, `name`, `panel`, `description`, `enabledLocales`, `unreadTotal` | initial widget configuration loaded |
| `configChanged` | `publicId`, `source`, `name`, `panel` | configuration refreshed (including admin preview) |
| `configForbidden` | `publicId` | tenant/origin rejected |
| `messageReceived` | `publicId`, `conversationId`, `messageId`, `senderType`, `createdAt`, `unreadCount`, `totalUnreadCount`, `preview`, `previewIncluded` | incoming agent/bot/system reply while the visitor is not viewing that conversation; deduplicated by message id |
| `unreadChanged` | `totalUnreadCount`, `conversations`, `reason`, `conversationId`, `updatedAt` | unread snapshot changed |
| `typingChanged` | `typing`, `conversationId` | support typing indicator changed |
| `conversationUpdated` | `conversationId`, `status`, `assignedAgent`, `assignedTo`, `reason`, `resolvedAt`, `archivedAt` | assignment, resolution, archive or reopening change |
| `call` | `callId`, `conversationId`, `direction`, `phase`, `reason`, `previousPhase`, `status` | widget audio-call state change |
| `externalLink` | `url`, `target` | host-controlled external navigation request; browser hosts that register an `externalLink` listener own navigation, otherwise `widget.js` opens the URL in a new tab |
| `sessionChanged` | `status`, `publicId`, `conversationId` | session `started`, `restored`, `expired`, or `identity_changed` |
| `connectionStateChanged` | `state` | realtime `connected`, `reconnecting`, or `disconnected` |
| `error` | `code`, `message`, `scope`, `retryable` | structured widget error |
| `pushPermissionChanged` | `status` | OS/browser notification permission `granted`, `denied`, `prompt`, or `unsupported` |
| `pushTokenChanged` | `provider`, `platform`, `registered`, `environment` | push token registered (`registered: true`) or removed (`false`) |
| `notificationOpened` | `publicId`, `conversationId`, `messageId` | notification tap opened the requested conversation/message |

`unreadChanged.conversations` is an array of
`{ conversationId, unreadCount, latestMessageId, latestMessageAt, unreadMessageIds }`.
`unreadCount` is exact (database-counted even above 100); `unreadMessageIds` is
bounded to the newest 100 ids per conversation and feeds message-ID dedupe.
`totalUnreadCount` covers every conversation for the visitor on the widget, not
just the 20 newest.
Reasons are `bootstrap`, `incoming`, `marked_read`, `reconcile`, `live`, or
`reset`. Unread counts include agent replies only (internal notes and
bot/system messages never count); viewing one conversation clears only that
conversation while the widget is open and the document visible.

`messageReceived.preview` carries up to 240 characters of the reply text when
the tenant's `push_preview_enabled` setting is on; when off, `preview` is
`null` and `previewIncluded` is `false` while all metadata stays available.

### Sanitization and bounds

Payloads are stripped to JSON-safe scalars before crossing the host boundary:
up to 40 nested keys, depth 4, 50 array entries, 4,000 string characters (IDs
are shorter per field). Hosts must still treat every field as untrusted and
re-validate values before acting on them.

## Host to widget

The host dispatches a `MessageEvent` to the widget page.

### Legacy commands

| `type` | Extra fields | Meaning |
| --- | --- | --- |
| `zintro-widget-open` | - | open the panel/resume a conversation |
| `zintro-widget-close` | - | native host is tearing down the WebView; end active calls/shares cleanly |
| `zintro-widget-prefill` | `prefill`, `themeColor`, `themeColorEnd`, `pagePath` | visitor identity and page context |

The widget only accepts a host message when `event.source === window.parent`
and, when an `origin` query value is present, `event.origin` equals it. The
native shim preserves both checks: it dispatches with `source: window.parent`
and `origin` equal to the `origin` query value the SDK put in the URL.

### Catalog commands

Hosts send commands in an envelope:

```json
{
  "type": "zintro-widget-command",
  "id": "cmd-1",
  "command": "getUnread",
  "args": {}
}
```

The widget replies with exactly one result using the same `id`:

```json
{ "type": "zintro-widget-command-result", "id": "cmd-1", "ok": true, "result": {} }
```

```json
{
  "type": "zintro-widget-command-result",
  "id": "cmd-1",
  "ok": false,
  "error": {
    "code": "push_identity_required",
    "message": "Signed visitor identity is required",
    "retryable": false,
    "scope": "push"
  }
}
```

`id` is a host-generated string (up to 120 characters); unknown commands or
malformed envelopes are ignored. Browser hosts queue commands sent before
`ready` and reject them after 15 seconds with `code: "timeout"`,
`retryable: true`, `scope: "command"`. Native SDKs also queue across page
reloads and fail pending commands when the widget is destroyed. Error fields
are bounded (80-character code, 500-character message, 60-character scope);
missing fields default to `widget_error`, `Widget command failed`, and
`scope: "widget"`.

| Command | Args | Result / behavior |
| --- | --- | --- |
| `getUnread` | `publicId?` | Authoritative snapshot `{ totalUnreadCount, conversations, updatedAt }` for the session's visitor on this widget; a different `publicId` fails with `invalid_public_id` |
| `markRead` | `conversationId?` | Clears unread for that conversation, or every visitor conversation when omitted, and returns the fresh snapshot; emits `unreadChanged` (`marked_read`) |
| `openConversation` | `publicId?`, `conversationId`, `messageId?`, `notificationOpened?` | Opens the panel and the exact conversation, restores a keep-alive-hidden native host, scrolls to `messageId` when present, and returns `{ conversationId, opened: true }`. A different `publicId` fails with `invalid_public_id`; missing conversation fails with `invalid_arguments`/`invalid_conversation`. When `notificationOpened` is true, also emits `notificationOpened` |
| `getState` | - | `{ open, minimized, visible, panelVisible, documentVisible, appForeground, maximized, activePanel, conversationId, unreadCount }` |
| `requestPushPermission` | - | Requests notification permission (browser `Notification.requestPermission()`; native hosts own the OS prompt) and returns `{ status }`; emits `pushPermissionChanged` |
| `getPushPermission` | - | Returns `{ status }` for `granted`, `denied`, `prompt`, or `unsupported` |
| `registerPushToken` | `provider` (`apns`/`fcm`), `platform` (`ios`/`android`), `token`, `environment?`, `locale?`, `device?` | Requires an active widget session and a valid signed visitor identity that matches the session's visitor id. Returns `{ device: { id, provider, platform, environment, locale, registered_at } }` and emits `pushTokenChanged` (`registered: true`) |
| `unregisterPushToken` | `provider`, `token`, `platform?` | Removes the matching token for this widget/visitor and returns `{ removed }`; emits `pushTokenChanged` (`registered: false`) |

Push token registration details:

- `provider: "apns"` pairs with `platform: "ios"`; `provider: "fcm"` pairs with
  `platform: "android"`. `environment` is `sandbox` or `production` (default
  `production`, APNs only). `device` may include bounded `model`,
  `os_version`, `app_version`, and `brand` metadata.
- Tokens are raw provider tokens. They are encrypted at rest, never logged or
  returned, and indexed only by an HMAC blind index scoped to the tenant,
  widget and token so re-registration refreshes the same device row.
- The server enforces a maximum of 20 active devices per visitor per widget;
  older rows are deactivated. A `(message_id, device_id)` delivery row
  deduplicates retries. Invalid provider tokens (`Unregistered`, `BadDeviceToken`,
  `DeviceNotForTopic`, `ExpiredToken`, 410) deactivate the device automatically.
- Common errors: `no_session` (no widget session yet), `invalid_provider` /
  `invalid_platform` / `invalid_token` (SDK argument validation),
  `push_identity_required` (missing/unsigned/rejected visitor identity),
  `rate_limited`, `push_register_failed` (network, validation or server error),
  `push_unregister_failed`.

The named catalog events are also exposed as direct browser listeners
(`window.ZinBot.on('<event>', handler)` returns an unsubscribe function;
`window.ZinBot.off` removes a handler) and as DOM CustomEvents
`zintro:widget-event` with `detail: { event, payload }` for legacy hosts.

## Push notification payloads

The backend sends APNs/FCM notifications for new agent replies when the
tenant's `push_enabled` setting is on and the visitor has active push devices.
The notification title is the widget name. The body is the reply preview when
`push_preview_enabled` is on, otherwise localized generic copy in the device's
stored locale (supported widget locales: `en`, `yo`, `ig`, `ha`, `es`, `fr`,
`de`, `pt`, `ar`, `hi`, `ja`; `New reply from <widget name>` in English).
FCM includes the tenant icon as `android.notification.image` when `iconUrl` is
absolute; APNs delivers it as custom `iconUrl` data for the host's notification
UI.

Data keys:

| Key | Value |
| --- | --- |
| `publicId` | tenant widget public id |
| `conversationId` | conversation to open |
| `messageId` | agent message id |
| `senderType` | `agent` |
| `createdAt` | message timestamp |
| `unreadCount` | conversation unread count after this message |
| `totalUnreadCount` | widget-wide unread count |
| `previewIncluded` | `true` when the body includes reply text |
| `deepLink` | `zintro://widget/<publicId>?conversation=<conversationId>&message=<messageId>` |
| `iconUrl` | tenant widget icon path when configured (brand token for host UI) |
| `widget_config_id` | tenant widget config id |

Host apps own the native push delegate and notification display, then pass the
received payload (including nested `data`/`payload` containers, camelCase or
snake_case keys) to `handleNotificationOpened(payload)` on the SDK. The SDK
opens the panel (restoring a keep-alive-hidden WebView), opens the target
conversation/message, and emits `notificationOpened`. On a cold start, call
`open(...)` first and then `handleNotificationOpened(payload)` once the widget
controller exists. The browser `ZinBot.handleNotificationOpened(payload)` opens
the panel itself. Notification delivery is best-effort after the agent reply is
stored; hidden native WebViews may be suspended by the OS, so
background/closed-app awareness relies on push plus `getUnread()`
reconciliation on foreground with message-id deduplication.

### Tenant push credentials

The widget settings Integrations tab stores `push_enabled`,
`push_preview_enabled`, and a `push_settings` credential bag. `mode: "shared"`
(default) resolves platform credentials from deployment environment on every
send:

- APNs: `WIDGET_PUSH_APNS_TEAM_ID`, `WIDGET_PUSH_APNS_KEY_ID`,
  `WIDGET_PUSH_APNS_BUNDLE_ID`, `WIDGET_PUSH_APNS_PRIVATE_KEY`,
  `WIDGET_PUSH_APNS_ENVIRONMENT` (optional, default `production`).
- FCM: `WIDGET_PUSH_FCM_PROJECT_ID`, `WIDGET_PUSH_FCM_SERVICE_ACCOUNT` (service
  account JSON).

`mode: "byo"` uses the tenant's stored APNs (`apns_team_id`, `apns_key_id`,
`apns_bundle_id`, `apns_environment`, `apns_private_key`) and FCM
(`fcm_project_id`, `fcm_service_account`) values encrypted at rest. Admin
responses never echo secrets; they only return `apns_private_key_configured`
and `fcm_service_account_configured` booleans. Saving with a secret omitted
preserves it; explicit `null` clears it. Missing, incomplete or unreadable
credentials fail closed and skip delivery rather than falling back to shared
credentials.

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

- forwards legacy widget-to-host types and versioned catalog event envelopes
  to native, with allow-lists, `publicId`/payload bounds and sanitization,
- exposes `window.__zintroNativeReceive(payload)` for host commands and
  command-result envelopes,
- exposes `window.__zintroNativeEmit(data)` so the page can send allow-listed
  host notices directly native without relying on self-posted messages,
- locks the native WebView viewport zoom (`maximum-scale=1`,
  `user-scalable=no`, `touch-action: pan-x pan-y`),
- is idempotent, so a second injection cannot double-forward,
- never logs payloads or evaluates strings.

The iOS and Android copies of the shim are intentionally duplicated (there is
no shared JavaScript build step); both are covered by unit tests and
`scripts/check-bridge-parity.mjs` asserts the same markers, catalog and
allow-lists.

## Native host options

All platform SDKs accept `keepAliveWhenMinimized` and `monitorIncoming`
(`monitorIncoming` implies keep-alive). When either is enabled, minimizing
hides but retains the controller/WebView so the realtime session keeps
receiving while the app is foreground; `restore()` or a new `open` shows it
again. Explicit `close`/`destroy` still fully tears down the WebView and its
realtime connection. On Android, `ZintroWidgetActivity(..., configuration)`
forwards keep-alive and `chatLocale` extras; embedded views can call
`setAppForeground(boolean)` for host background/foreground transitions. On iOS
the controller observes app background/foreground notifications. Native
`visibilityChanged.appForeground` uses that state plus document visibility.

`maximize` carries `expanded` in Capacitor/Flutter named events (and in the
Capacitor/Flutter legacy `widgetEvent` payload); native Swift/Kotlin hosts can
read `controller.isMaximized` / `view.isMaximized` alongside the event.
