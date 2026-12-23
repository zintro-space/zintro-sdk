import { WebPlugin } from '@capacitor/core'
import type {
  ZintroWidgetActivateConversationResult,
  ZintroWidgetCommand,
  ZintroWidgetEventType,
  ZintroWidgetHostEventName,
  ZintroWidgetNotificationOpenResult,
  ZintroWidgetNotificationOpenedPayload,
  ZintroWidgetOptions,
  ZintroWidgetPlugin,
  ZintroWidgetPushPermissionChangedPayload,
  ZintroWidgetRegisterPushTokenOptions,
  ZintroWidgetRegisterPushTokenResult,
  ZintroWidgetState,
  ZintroWidgetUnreadSnapshot,
  ZintroWidgetUnregisterPushTokenOptions,
  ZintroWidgetUnregisterPushTokenResult,
} from './definitions.js'

interface ZinBotApi {
  open?: () => unknown
  close?: () => unknown
  getUnread?: (options?: Record<string, unknown>) => unknown
  markRead?: (options?: Record<string, unknown>) => unknown
  openConversation?: (options?: Record<string, unknown>) => unknown
  getState?: () => unknown
  requestPushPermission?: () => unknown
  getPushPermission?: () => unknown
  registerPushToken?: (options?: Record<string, unknown>) => unknown
  unregisterPushToken?: (options?: Record<string, unknown>) => unknown
  handleNotificationOpened?: (payload?: Record<string, unknown>) => unknown
  on?: (event: string, handler: (payload: Record<string, unknown>) => void) => unknown
  off?: (event: string, handler: (payload: Record<string, unknown>) => void) => unknown
}

interface ZintroWindow extends Window {
  ZinBot?: ZinBotApi
}

const EVENT_TYPES: Record<string, ZintroWidgetEventType> = {
  'zintro-widget-ready': 'ready',
  'zintro-widget-minimize': 'minimize',
  'zintro-widget-maximize': 'maximize',
  'zintro-widget-config-forbidden': 'configForbidden',
}

const CATALOG_EVENT_NAMES: readonly ZintroWidgetHostEventName[] = [
  'ready',
  'open',
  'minimize',
  'close',
  'maximize',
  'visibilityChanged',
  'configLoaded',
  'configChanged',
  'configForbidden',
  'messageReceived',
  'unreadChanged',
  'typingChanged',
  'conversationUpdated',
  'call',
  'externalLink',
  'sessionChanged',
  'connectionStateChanged',
  'error',
  'pushPermissionChanged',
  'pushTokenChanged',
  'notificationOpened',
]

const LEGACY_NAMED_EVENTS: ReadonlySet<string> = new Set([
  'ready',
  'minimize',
  'maximize',
  'configForbidden',
])

function isCatalogEventName(value: unknown): value is ZintroWidgetHostEventName {
  return typeof value === 'string' && (CATALOG_EVENT_NAMES as readonly string[]).includes(value)
}

function asRecord(value: unknown): Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value)
    ? (value as Record<string, unknown>)
    : {}
}

/**
 * Browser fallback: uses the existing `widget.js` embed instead of a native
 * host, so the web keeps exactly the same launcher and panel.
 */
export class ZintroWidgetWeb extends WebPlugin implements ZintroWidgetPlugin {
  private options: ZintroWidgetOptions | null = null
  private widgetOrigin = 'https://zintro.space'
  private script: HTMLScriptElement | null = null
  private loading: Promise<void> | null = null
  private listenerInstalled = false

  async open(options: ZintroWidgetOptions): Promise<void> {
    this.options = options
    this.widgetOrigin = normalizeOrigin(options.widgetOrigin ?? 'https://zintro.space')
    this.installListener()
    await this.ensureScript(options)
    const api = await this.waitForApi()
    if (api === null) {
      throw new Error('ZinTro widget did not initialise')
    }
    api.open?.()
  }

  async close(): Promise<void> {
    getWindow().ZinBot?.close?.()
  }

  async send(command: ZintroWidgetCommand): Promise<void> {
    const frame = this.frame()
    if (frame?.contentWindow == null) {
      throw new Error('ZinTro widget is not loaded')
    }
    frame.contentWindow.postMessage(toPayload(command), this.widgetOrigin)
  }

  async getUnread(options?: { publicId?: string }): Promise<ZintroWidgetUnreadSnapshot> {
    const api = await this.requireApi()
    if (api.getUnread === undefined) {
      throw new Error('ZinTro widget does not support getUnread')
    }
    const result = asRecord(await api.getUnread(options ?? {}))
    return result as unknown as ZintroWidgetUnreadSnapshot
  }

  async markRead(options?: { conversationId?: string }): Promise<ZintroWidgetUnreadSnapshot> {
    const api = await this.requireApi()
    if (api.markRead === undefined) {
      throw new Error('ZinTro widget does not support markRead')
    }
    const result = asRecord(await api.markRead(options ?? {}))
    return result as unknown as ZintroWidgetUnreadSnapshot
  }

  async openConversation(options: {
    publicId?: string
    conversationId: string
    messageId?: string
  }): Promise<ZintroWidgetActivateConversationResult> {
    const api = await this.requireApi()
    if (api.openConversation === undefined) {
      throw new Error('ZinTro widget does not support openConversation')
    }
    const result = asRecord(await api.openConversation(options))
    return result as unknown as ZintroWidgetActivateConversationResult
  }

  async getState(): Promise<ZintroWidgetState> {
    const api = await this.requireApi()
    if (api.getState === undefined) {
      throw new Error('ZinTro widget does not support getState')
    }
    const result = asRecord(await api.getState())
    return result as unknown as ZintroWidgetState
  }

  async getPushPermission(): Promise<{ status: ZintroWidgetPushPermissionChangedPayload['status'] }> {
    const api = await this.requireApi()
    if (api.getPushPermission === undefined) {
      throw new Error('ZinTro widget does not support getPushPermission')
    }
    const result = asRecord(await api.getPushPermission())
    return { status: normalizePermissionStatus(result['status']) }
  }

  async requestPushPermission(): Promise<{
    status: ZintroWidgetPushPermissionChangedPayload['status']
  }> {
    const api = await this.requireApi()
    if (api.requestPushPermission === undefined) {
      throw new Error('ZinTro widget does not support requestPushPermission')
    }
    const result = asRecord(await api.requestPushPermission())
    return { status: normalizePermissionStatus(result['status']) }
  }

  async registerPushToken(
    options: ZintroWidgetRegisterPushTokenOptions
  ): Promise<ZintroWidgetRegisterPushTokenResult> {
    const api = await this.requireApi()
    if (api.registerPushToken === undefined) {
      throw new Error('ZinTro widget does not support registerPushToken')
    }
    const result = asRecord(
      await api.registerPushToken(options as unknown as Record<string, unknown>)
    )
    return result as ZintroWidgetRegisterPushTokenResult
  }

  async unregisterPushToken(
    options: ZintroWidgetUnregisterPushTokenOptions
  ): Promise<ZintroWidgetUnregisterPushTokenResult> {
    const api = await this.requireApi()
    if (api.unregisterPushToken === undefined) {
      throw new Error('ZinTro widget does not support unregisterPushToken')
    }
    const result = asRecord(
      await api.unregisterPushToken(options as unknown as Record<string, unknown>)
    )
    return { removed: result['removed'] === true }
  }

  async handleNotificationOpened(
    payload: ZintroWidgetNotificationOpenedPayload & { [key: string]: unknown }
  ): Promise<ZintroWidgetNotificationOpenResult> {
    const api = await this.requireApi()
    if (api.handleNotificationOpened === undefined) {
      throw new Error('ZinTro widget does not support handleNotificationOpened')
    }
    const result = asRecord(await api.handleNotificationOpened(payload))
    return result as ZintroWidgetNotificationOpenResult
  }

  private frame(): HTMLIFrameElement | null {
    const element = document.querySelector('iframe[data-zintro-global-widget]')
    return element instanceof HTMLIFrameElement ? element : null
  }

  private async requireApi(): Promise<ZinBotApi> {
    const existing = getWindow().ZinBot
    if (existing !== undefined) return existing
    const api = await this.waitForApi()
    if (api === null) {
      throw new Error('ZinTro widget did not initialise')
    }
    return api
  }

  /**
   * `widget.js` sets `window.ZinBot` only after its config request resolves,
   * so the script's `load` event is earlier than the API. Wait for it with a
   * bounded poll instead of racing.
   */
  private async waitForApi(timeoutMs = 15_000): Promise<ZinBotApi | null> {
    const deadline = Date.now() + timeoutMs
    for (;;) {
      const api = getWindow().ZinBot
      if (api !== undefined) return api
      if (Date.now() >= deadline) return null
      await new Promise<void>((resolve) => {
        setTimeout(resolve, 50)
      })
    }
  }

  private ensureScript(options: ZintroWidgetOptions): Promise<void> {
    if (this.script?.isConnected === true) return Promise.resolve()
    const existing = document.querySelector('script[data-zintro-sdk-widget]')
    if (existing instanceof HTMLScriptElement && existing.isConnected) {
      this.script = existing
      return Promise.resolve()
    }
    if (this.loading !== null) return this.loading
    this.loading = new Promise<void>((resolve, reject) => {
      const script = document.createElement('script')
      script.src = `${this.widgetOrigin}/widget.js`
      script.async = true
      script.dataset.zintroSdkWidget = 'true'
      script.dataset.publicId = options.publicId
      if (options.apiOrigin !== undefined) script.dataset.apiOrigin = options.apiOrigin
      if (options.hidePrefill === true) script.dataset.hidePrefill = 'true'
      if (options.chatLocale !== undefined && options.chatLocale.trim() !== '') {
        script.dataset.chatLocale = options.chatLocale.trim()
      }
      script.onload = () => {
        this.script = script
        this.loading = null
        resolve()
      }
      script.onerror = () => {
        script.remove()
        this.loading = null
        reject(new Error('Failed to load the ZinTro widget'))
      }
      document.head.appendChild(script)
    })
    return this.loading
  }

  private installListener(): void {
    if (this.listenerInstalled) return
    this.listenerInstalled = true
    window.addEventListener('message', (event: MessageEvent) => {
      const frame = this.frame()
      if (frame === null || event.source !== frame.contentWindow) return
      if (event.origin !== this.widgetOrigin) return
      const payload = event.data as { type?: unknown } | null
      if (payload === null || typeof payload.type !== 'string') return
      const record = asRecord(payload)
      const legacyType = EVENT_TYPES[payload.type]
      if (legacyType !== undefined) {
        this.handleLegacyEvent(legacyType, record)
        return
      }
      if (payload.type === 'zintro-widget-event') {
        this.handleEnvelope(record)
      }
    })
  }

  private handleLegacyEvent(
    type: ZintroWidgetEventType,
    record: Record<string, unknown>
  ): void {
    if (type === 'ready') this.sendPrefill()
    const publicId =
      type === 'configForbidden' && typeof record['publicId'] === 'string'
        ? record['publicId'].slice(0, 200)
        : undefined
    this.notifyListeners('widgetEvent', publicId === undefined ? { type } : { type, publicId })
    let namedPayload: Record<string, unknown> = {}
    if (type === 'maximize') {
      namedPayload = {
        expanded: typeof record['expanded'] === 'boolean' ? record['expanded'] : false,
      }
    } else if (type === 'configForbidden' && publicId !== undefined) {
      namedPayload = { publicId }
    }
    this.notifyNamed(type, namedPayload)
  }

  private handleEnvelope(record: Record<string, unknown>): void {
    const name = record['event']
    if (!isCatalogEventName(name)) return
    const payload = asRecord(record['payload'])
    if (name === 'ready') this.sendPrefill()
    this.notifyNamed(name, payload)
    if (!LEGACY_NAMED_EVENTS.has(name)) return
    const legacy: Record<string, unknown> = { type: name }
    if (name === 'configForbidden' && typeof payload['publicId'] === 'string') {
      legacy['publicId'] = payload['publicId'].slice(0, 200)
    }
    if (name === 'maximize' && typeof payload['expanded'] === 'boolean') {
      legacy['expanded'] = payload['expanded']
    }
    this.notifyListeners('widgetEvent', legacy)
  }

  private notifyNamed(name: ZintroWidgetHostEventName, payload: Record<string, unknown>): void {
    void this.notifyListeners(name, payload)
  }

  private sendPrefill(): void {
    const options = this.options
    if (options === null) return
    void this.send({
      type: 'prefill',
      prefill: options.prefill ?? {},
      themeColor: options.themeColor,
      themeColorEnd: options.themeColorEnd,
      pagePath: pagePathOf(options.pagePath),
    }).catch(() => undefined)
  }
}

function getWindow(): ZintroWindow {
  return window as ZintroWindow
}

function normalizeOrigin(value: string): string {
  const origin = new URL(value).origin
  if (origin === 'null') throw new Error('invalid widgetOrigin')
  return origin
}

function normalizePermissionStatus(
  value: unknown
): ZintroWidgetPushPermissionChangedPayload['status'] {
  return value === 'granted' || value === 'denied' || value === 'prompt' || value === 'unsupported'
    ? value
    : 'unsupported'
}

function pagePathOf(value: string | undefined): string | undefined {
  if (value === undefined) return undefined
  const path = value.split('?')[0]?.split('#')[0]?.slice(0, 300) ?? ''
  return path === '' ? undefined : path
}

function toPayload(command: ZintroWidgetCommand): Record<string, unknown> {
  if (command.type === 'open') return { type: 'zintro-widget-open' }
  const payload: Record<string, unknown> = {
    type: 'zintro-widget-prefill',
    prefill: command.prefill ?? {},
  }
  if (command.themeColor !== undefined && command.themeColorEnd !== undefined) {
    payload.themeColor = command.themeColor
    payload.themeColorEnd = command.themeColorEnd
  }
  if (command.pagePath !== undefined) payload.pagePath = command.pagePath
  return payload
}
