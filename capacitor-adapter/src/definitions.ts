import type { PluginListenerHandle } from '@capacitor/core'

/** Values the native widget host needs; mirrors the iOS/Android SDK config. */
export interface ZintroWidgetOptions {
  /** Tenant widget id from the embed snippet (`data-public-id`). */
  publicId: string
  /** Widget origin, defaults to https://zintro.space. */
  widgetOrigin?: string
  /** API origin when the widget should talk to a non-default backend. */
  apiOrigin?: string
  /** Origin of the embedding app, sent as the `origin` query value. */
  siteOrigin?: string
  /** Hide intake fields already supplied through prefill. */
  hidePrefill?: boolean
  /** Visitor identity fields (email, name, plan, ...). */
  prefill?: Record<string, string>
  /** Host page path shown to support agents. Query/hash are stripped. */
  pagePath?: string
  /** Optional host theme colors for the widget accent. */
  themeColor?: string
  themeColorEnd?: string
  /** Preferred chat language (BCP-47 tag, e.g. "es" or "fr-CA") for CIYL. */
  chatLocale?: string
  /** Top panel shape from the widget setting; defaults to rounded. */
  panelCorners?: 'rounded' | 'flat'
  /** Retain/hide the WebView on minimize so the realtime socket stays alive. */
  keepAliveWhenMinimized?: boolean
  /** Keep receiving messages while minimized. Implies keep-alive. */
  monitorIncoming?: boolean
}

export type ZintroWidgetLegacyEventType =
  | 'ready'
  | 'minimize'
  | 'maximize'
  | 'configForbidden'

/** Legacy `widgetEvent` listener type; only the original four events. */
export type ZintroWidgetEventType = ZintroWidgetLegacyEventType

export interface ZintroWidgetEvent {
  type: ZintroWidgetEventType
  /** Present for configForbidden. */
  publicId?: string
  /** Present for maximize when known. */
  expanded?: boolean
}

export type ZintroWidgetPushPermissionStatus = 'granted' | 'denied' | 'prompt' | 'unsupported'
export type ZintroWidgetCallPhase =
  | 'incoming'
  | 'outgoing'
  | 'accepted'
  | 'active'
  | 'ended'
  | 'missed'
  | 'failed'
export type ZintroWidgetConnectionState = 'connected' | 'reconnecting' | 'disconnected'
export type ZintroWidgetSessionStatus =
  | 'started'
  | 'restored'
  | 'expired'
  | 'identity_changed'

export type ZintroWidgetReadyPayload = Record<string, never>
export interface ZintroWidgetOpenPayload {
  reason?: string | null
  conversationId?: string | null
}
export interface ZintroWidgetClosePayload {
  reason?: string | null
}
export interface ZintroWidgetMaximizePayload {
  expanded?: boolean
}
export interface ZintroWidgetVisibilityPayload {
  visible: boolean
  panelVisible: boolean
  minimized: boolean
  documentVisible: boolean
  appForeground: boolean
}
export interface ZintroWidgetConfigLoadedPayload {
  publicId?: string | null
  name?: string | null
  panel?: string | null
  description?: string | null
  enabledLocales?: string[]
  unreadTotal?: number
}
export interface ZintroWidgetConfigChangedPayload {
  publicId?: string | null
  source?: string | null
  name?: string | null
  panel?: string | null
}
export interface ZintroWidgetConfigForbiddenPayload {
  publicId?: string | null
}
export interface ZintroWidgetUnreadConversation {
  conversationId: string | null
  unreadCount: number
  latestMessageId?: string | null
  latestMessageAt?: string | null
  unreadMessageIds?: string[]
}
export interface ZintroWidgetUnreadSnapshot {
  totalUnreadCount: number
  conversations: ZintroWidgetUnreadConversation[]
  updatedAt?: string | null
}
export interface ZintroWidgetMessageReceivedPayload {
  publicId?: string | null
  conversationId?: string | null
  messageId?: string | null
  senderType?: string | null
  createdAt?: string | null
  unreadCount: number
  totalUnreadCount: number
  preview: string | null
  previewIncluded: boolean
}
export interface ZintroWidgetUnreadChangedPayload extends ZintroWidgetUnreadSnapshot {
  reason?: string | null
  conversationId?: string | null
}
export interface ZintroWidgetTypingChangedPayload {
  typing: boolean
  conversationId?: string | null
}
export interface ZintroWidgetConversationUpdatedPayload {
  conversationId?: string | null
  status?: string | null
  assignedAgent?: string | null
  assignedTo?: string | null
  reason?: string | null
  resolvedAt?: string | null
  archivedAt?: string | null
}
export interface ZintroWidgetCallPayload {
  callId: string | null
  conversationId?: string | null
  direction?: string | null
  phase: ZintroWidgetCallPhase
  reason?: string | null
  previousPhase?: ZintroWidgetCallPhase | null
  status?: string | null
}
export interface ZintroWidgetExternalLinkPayload {
  url?: string | null
  target?: string | null
}
export interface ZintroWidgetSessionChangedPayload {
  status: ZintroWidgetSessionStatus
  publicId?: string | null
  conversationId?: string | null
}
export interface ZintroWidgetConnectionStateChangedPayload {
  state: ZintroWidgetConnectionState
}
export interface ZintroWidgetErrorPayload {
  code: string
  message: string
  scope: string
  retryable: boolean
}
export interface ZintroWidgetPushPermissionChangedPayload {
  status: ZintroWidgetPushPermissionStatus
}
export interface ZintroWidgetPushTokenChangedPayload {
  provider?: string | null
  platform?: string | null
  registered: boolean
  environment?: string | null
}
export interface ZintroWidgetNotificationOpenedPayload {
  publicId?: string | null
  conversationId?: string | null
  messageId?: string | null
}

/** Full catalog of host-bound events (SDK 1.1+). */
export interface ZintroWidgetEventPayloads {
  ready: ZintroWidgetReadyPayload
  open: ZintroWidgetOpenPayload
  minimize: ZintroWidgetReadyPayload
  close: ZintroWidgetClosePayload
  maximize: ZintroWidgetMaximizePayload
  visibilityChanged: ZintroWidgetVisibilityPayload
  configLoaded: ZintroWidgetConfigLoadedPayload
  configChanged: ZintroWidgetConfigChangedPayload
  configForbidden: ZintroWidgetConfigForbiddenPayload
  messageReceived: ZintroWidgetMessageReceivedPayload
  unreadChanged: ZintroWidgetUnreadChangedPayload
  typingChanged: ZintroWidgetTypingChangedPayload
  conversationUpdated: ZintroWidgetConversationUpdatedPayload
  call: ZintroWidgetCallPayload
  externalLink: ZintroWidgetExternalLinkPayload
  sessionChanged: ZintroWidgetSessionChangedPayload
  connectionStateChanged: ZintroWidgetConnectionStateChangedPayload
  error: ZintroWidgetErrorPayload
  pushPermissionChanged: ZintroWidgetPushPermissionChangedPayload
  pushTokenChanged: ZintroWidgetPushTokenChangedPayload
  notificationOpened: ZintroWidgetNotificationOpenedPayload
}

export type ZintroWidgetHostEventName = keyof ZintroWidgetEventPayloads
export type ZintroWidgetCatalogEventName = ZintroWidgetHostEventName

export interface ZintroWidgetState {
  open: boolean
  minimized: boolean
  visible: boolean
  panelVisible: boolean
  documentVisible: boolean
  appForeground: boolean
  maximized: boolean
  activePanel: string | null
  conversationId: string | null
  unreadCount: number
}

export interface ZintroWidgetActivateConversationResult {
  conversationId: string | null
  opened: unknown
}

export interface ZintroWidgetRegisterPushTokenOptions {
  provider: 'apns' | 'fcm'
  platform: 'ios' | 'android'
  token: string
  environment?: string
  locale?: string
  device?: Record<string, unknown>
}

export interface ZintroWidgetRegisterPushTokenResult {
  device?: {
    id?: string
    provider?: string
    platform?: string
    environment?: string
    locale?: string
    registered_at?: string
  }
  [key: string]: unknown
}

export interface ZintroWidgetUnregisterPushTokenOptions {
  provider: 'apns' | 'fcm'
  token: string
  platform?: 'ios' | 'android'
}

export interface ZintroWidgetUnregisterPushTokenResult {
  removed: boolean
}

export interface ZintroWidgetNotificationOpenResult {
  conversationId?: string | null
  opened?: unknown
}

export type ZintroWidgetCommand =
  | { type: 'open' }
  | {
      type: 'prefill'
      prefill?: Record<string, string>
      themeColor?: string
      themeColorEnd?: string
      pagePath?: string
    }

export interface ZintroWidgetPlugin {
  /** Presents the widget natively (sheet on iOS, full-screen dialog on Android). */
  open(options: ZintroWidgetOptions): Promise<void>
  /** Dismisses the widget if it is open and releases the WebView. */
  close(): Promise<void>
  /** Sends a host command to the already-open widget. */
  send(command: ZintroWidgetCommand): Promise<void>
  /** Authoritative widget-wide and per-conversation unread snapshot. */
  getUnread(options?: { publicId?: string }): Promise<ZintroWidgetUnreadSnapshot>
  /** Clears unread for one conversation, or all when omitted. */
  markRead(options?: { conversationId?: string }): Promise<ZintroWidgetUnreadSnapshot>
  /** Opens an exact conversation (optionally focusing a message). */
  openConversation(options: {
    publicId?: string
    conversationId: string
    messageId?: string
  }): Promise<ZintroWidgetActivateConversationResult>
  /** Current widget presentation/visibility state. */
  getState(): Promise<ZintroWidgetState>
  /** Current OS notification permission status. */
  getPushPermission(): Promise<{ status: ZintroWidgetPushPermissionStatus }>
  /** Requests OS notification permission and resolves with the result. */
  requestPushPermission(): Promise<{ status: ZintroWidgetPushPermissionStatus }>
  /** Registers an APNs/FCM token with the widget session. */
  registerPushToken(
    options: ZintroWidgetRegisterPushTokenOptions
  ): Promise<ZintroWidgetRegisterPushTokenResult>
  /** Removes a previously registered push token. */
  unregisterPushToken(
    options: ZintroWidgetUnregisterPushTokenOptions
  ): Promise<ZintroWidgetUnregisterPushTokenResult>
  /** Handles a notification tap and opens the requested conversation/message. */
  handleNotificationOpened(
    payload: ZintroWidgetNotificationOpenedPayload & { [key: string]: unknown }
  ): Promise<ZintroWidgetNotificationOpenResult>

  addListener(
    eventName: 'widgetEvent',
    listener: (event: ZintroWidgetEvent) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'ready',
    listener: (event: ZintroWidgetReadyPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'open',
    listener: (event: ZintroWidgetOpenPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'minimize',
    listener: (event: ZintroWidgetReadyPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'close',
    listener: (event: ZintroWidgetClosePayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'maximize',
    listener: (event: ZintroWidgetMaximizePayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'visibilityChanged',
    listener: (event: ZintroWidgetVisibilityPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'configLoaded',
    listener: (event: ZintroWidgetConfigLoadedPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'configChanged',
    listener: (event: ZintroWidgetConfigChangedPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'configForbidden',
    listener: (event: ZintroWidgetConfigForbiddenPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'messageReceived',
    listener: (event: ZintroWidgetMessageReceivedPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'unreadChanged',
    listener: (event: ZintroWidgetUnreadChangedPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'typingChanged',
    listener: (event: ZintroWidgetTypingChangedPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'conversationUpdated',
    listener: (event: ZintroWidgetConversationUpdatedPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'call',
    listener: (event: ZintroWidgetCallPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'externalLink',
    listener: (event: ZintroWidgetExternalLinkPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'sessionChanged',
    listener: (event: ZintroWidgetSessionChangedPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'connectionStateChanged',
    listener: (event: ZintroWidgetConnectionStateChangedPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'error',
    listener: (event: ZintroWidgetErrorPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'pushPermissionChanged',
    listener: (event: ZintroWidgetPushPermissionChangedPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'pushTokenChanged',
    listener: (event: ZintroWidgetPushTokenChangedPayload) => void
  ): Promise<PluginListenerHandle>
  addListener(
    eventName: 'notificationOpened',
    listener: (event: ZintroWidgetNotificationOpenedPayload) => void
  ): Promise<PluginListenerHandle>
  removeAllListeners(): Promise<void>
}
