package space.zintro.widget

/** Messages the widget page sends to its host. */
sealed class ZintroWidgetEvent {
    data object Ready : ZintroWidgetEvent()
    data object Minimize : ZintroWidgetEvent()
    data object Maximize : ZintroWidgetEvent()
    data class ConfigForbidden(val publicId: String?) : ZintroWidgetEvent()

    companion object {
        const val READY_TYPE = "zintro-widget-ready"
        const val MINIMIZE_TYPE = "zintro-widget-minimize"
        const val MAXIMIZE_TYPE = "zintro-widget-maximize"
        const val CONFIG_FORBIDDEN_TYPE = "zintro-widget-config-forbidden"

        /** Parses the allow-listed types only; anything else is ignored. */
        fun from(type: String, publicId: String? = null): ZintroWidgetEvent? = when (type) {
            READY_TYPE -> Ready
            MINIMIZE_TYPE -> Minimize
            MAXIMIZE_TYPE -> Maximize
            CONFIG_FORBIDDEN_TYPE -> ConfigForbidden(
                publicId?.trim()?.takeIf { it.isNotEmpty() }?.take(MAXIMUM_PUBLIC_ID_LENGTH),
            )
            else -> null
        }

        private const val MAXIMUM_PUBLIC_ID_LENGTH = 200
    }
}
