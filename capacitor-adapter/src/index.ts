import { registerPlugin } from '@capacitor/core'
import type { ZintroWidgetPlugin } from './definitions.js'

/**
 * Native widget host.
 *
 * On iOS and Android this presents the widget in a native WebView with IME-safe
 * layout. In a plain browser it falls back to the existing `widget.js` embed.
 */
const ZintroWidget = registerPlugin<ZintroWidgetPlugin>('ZintroWidget', {
  web: () => import('./web.js').then((module) => new module.ZintroWidgetWeb()),
})

export * from './definitions.js'
export { ZintroWidget }
