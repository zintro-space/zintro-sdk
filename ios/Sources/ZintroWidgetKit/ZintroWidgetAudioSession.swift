#if canImport(UIKit)
import AVFoundation

@MainActor
protocol ZintroWidgetAudioSessionControlling {
    var category: AVAudioSession.Category { get }
    var mode: AVAudioSession.Mode { get }
    var categoryOptions: AVAudioSession.CategoryOptions { get }
    var preferredSampleRate: Double { get }
    var preferredIOBufferDuration: TimeInterval { get }
    func setCategory(
        _ category: AVAudioSession.Category,
        mode: AVAudioSession.Mode,
        options: AVAudioSession.CategoryOptions
    ) throws
    func setPreferredSampleRate(_ sampleRate: Double) throws
    func setPreferredIOBufferDuration(_ duration: TimeInterval) throws
    func setActive(_ active: Bool, options: AVAudioSession.SetActiveOptions) throws
}

@MainActor
private final class SystemAudioSession: ZintroWidgetAudioSessionControlling {
    private let session = AVAudioSession.sharedInstance()

    var category: AVAudioSession.Category { session.category }
    var mode: AVAudioSession.Mode { session.mode }
    var categoryOptions: AVAudioSession.CategoryOptions { session.categoryOptions }
    var preferredSampleRate: Double { session.preferredSampleRate }
    var preferredIOBufferDuration: TimeInterval { session.preferredIOBufferDuration }

    func setCategory(
        _ category: AVAudioSession.Category,
        mode: AVAudioSession.Mode,
        options: AVAudioSession.CategoryOptions
    ) throws {
        try session.setCategory(category, mode: mode, options: options)
    }

    func setPreferredSampleRate(_ sampleRate: Double) throws {
        try session.setPreferredSampleRate(sampleRate)
    }

    func setPreferredIOBufferDuration(_ duration: TimeInterval) throws {
        try session.setPreferredIOBufferDuration(duration)
    }

    func setActive(_ active: Bool, options: AVAudioSession.SetActiveOptions) throws {
        try session.setActive(active, options: options)
    }
}

/// Switches the host audio session into voice-chat processing while the
/// widget captures the microphone, then restores whatever the host had.
@MainActor
final class ZintroWidgetAudioSession {
    private static let preferredSampleRate = 48_000.0
    private static let preferredIOBufferDuration: TimeInterval = 0.005

    private struct SavedConfiguration {
        let category: AVAudioSession.Category
        let mode: AVAudioSession.Mode
        let options: AVAudioSession.CategoryOptions
        let preferredSampleRate: Double
        let preferredIOBufferDuration: TimeInterval
    }

    private let session: any ZintroWidgetAudioSessionControlling
    private var saved: SavedConfiguration?
    private var activated = false

    init(session: (any ZintroWidgetAudioSessionControlling)? = nil) {
        self.session = session ?? SystemAudioSession()
    }

    func activateForVoiceCapture() {
        if saved == nil {
            saved = SavedConfiguration(
                category: session.category,
                mode: session.mode,
                options: session.categoryOptions,
                preferredSampleRate: session.preferredSampleRate,
                preferredIOBufferDuration: session.preferredIOBufferDuration
            )
        }
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .voiceChat,
                options: [.defaultToSpeaker, .allowBluetoothHFP]
            )
            try? session.setPreferredSampleRate(Self.preferredSampleRate)
            try? session.setPreferredIOBufferDuration(Self.preferredIOBufferDuration)
            try session.setActive(true, options: [])
            activated = true
        } catch {
            // Hosts own audio routing; leave WebKit's session intact if the
            // voice-chat configuration is not allowed.
        }
    }

    func restore() {
        guard let saved else {
            return
        }
        self.saved = nil
        if activated {
            activated = false
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
        try? session.setCategory(saved.category, mode: saved.mode, options: saved.options)
        try? session.setPreferredSampleRate(saved.preferredSampleRate)
        try? session.setPreferredIOBufferDuration(saved.preferredIOBufferDuration)
    }
}
#endif
