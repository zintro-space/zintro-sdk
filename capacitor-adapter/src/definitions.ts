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
}

export type ZintroWidgetEventType = 'ready' | 'minimize' | 'maximize' | 'configForbidden'

export interface ZintroWidgetEvent {
  type: ZintroWidgetEventType
  /** Present for configForbidden. */
  publicId?: string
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
  /** Dismisses the widget if it is open. */
  close(): Promise<void>
  /** Sends a host command to the already-open widget. */
  send(command: ZintroWidgetCommand): Promise<void>
  addListener(
    eventName: 'widgetEvent',
    listener: (event: ZintroWidgetEvent) => void
  ): Promise<PluginListenerHandle>
  removeAllListeners(): Promise<void>
}
