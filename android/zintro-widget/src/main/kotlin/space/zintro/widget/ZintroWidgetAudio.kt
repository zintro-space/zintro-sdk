package space.zintro.widget

import android.content.Context
import android.media.AudioManager

internal interface ZintroWidgetAudioMode {
    val mode: Int
    fun setMode(mode: Int)
}

private class SystemAudioMode(private val manager: AudioManager) : ZintroWidgetAudioMode {
    override val mode: Int
        get() = manager.mode

    override fun setMode(mode: Int) {
        manager.mode = mode
    }
}

/**
 * Puts the host audio stack into communication mode while the widget captures
 * the microphone and restores the previous route on teardown. Communication
 * mode enables the platform voice-processing path (echo cancellation, noise
 * suppression, and gain control) for WebView audio capture.
 */
internal class ZintroWidgetAudio(private val audio: ZintroWidgetAudioMode?) {
    constructor(context: Context) : this(
        (context.applicationContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager)
            ?.let(::SystemAudioMode),
    )

    private var previousMode: Int? = null

    fun activateForVoiceCapture() {
        val route = audio ?: return
        val current = route.mode
        if (current == AudioManager.MODE_IN_COMMUNICATION) return
        if (previousMode == null) {
            previousMode = current
        }
        route.setMode(AudioManager.MODE_IN_COMMUNICATION)
    }

    fun restore() {
        val route = audio ?: return
        val saved = previousMode ?: return
        previousMode = null
        if (route.mode == AudioManager.MODE_IN_COMMUNICATION) {
            route.setMode(saved)
        }
    }
}
