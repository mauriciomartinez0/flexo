import AVFoundation
import AudioToolbox
import FlexoKit
import HealthKit
import SwiftUI
import UIKit
import UserNotifications

enum StretchImages {
    /// Las fotos se decodifican una vez y se reutilizan (la vista de sesión se redibuja cada segundo).
    private static let cache = NSCache<NSString, UIImage>()

    static func url(for stretch: Stretch, index: Int) -> URL? {
        guard !stretch.images.isEmpty else { return nil }
        let file = stretch.images[index % stretch.images.count]
        return Bundle.main.url(forResource: (file as NSString).deletingPathExtension, withExtension: "jpg",
                               subdirectory: "Stretches/\(stretch.id)")
    }

    static func image(for stretch: Stretch, index: Int = 0) -> UIImage? {
        guard let url = url(for: stretch, index: index) else { return nil }
        let key = url.path as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}

struct StretchImage: View {
    let stretch: Stretch
    var index = 0

    var body: some View {
        if let image = StretchImages.image(for: stretch, index: index) {
            Image(uiImage: image).resizable().scaledToFill()
        } else {
            Image(systemName: stretch.primaryArea?.symbol ?? "figure.flexibility")
                .font(.largeTitle).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// Pitidos, voz y vibración durante una sesión.
///
/// La sesión de audio solo se activa mientras suena algo: así la música de otras apps baja
/// durante la voz y vuelve a su volumen enseguida, no durante toda la rutina.
@MainActor
final class Coach: NSObject, AVSpeechSynthesizerDelegate {
    private let speech = AVSpeechSynthesizer()
    private var players: [String: AVAudioPlayer] = [:]
    private var releaseTask: Task<Void, Never>?

    override init() {
        super.init()
        speech.delegate = self
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .voicePrompt,
                                                         options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        // Sonidos propios: a diferencia de los del sistema, se oyen aunque el iPhone esté en silencio.
        for name in ["tick", "go"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "wav"), let player = try? AVAudioPlayer(contentsOf: url) {
                player.prepareToPlay()
                players[name] = player
            }
        }
    }

    func countdown(_ settings: AppSettings) {
        if settings.soundsOn { play("tick") }
        if settings.hapticsOn { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    }

    func start(_ text: String, settings: AppSettings) {
        if settings.soundsOn { play("go") }
        if settings.hapticsOn { UINotificationFeedbackGenerator().notificationOccurred(.success) }
        guard settings.voiceOn else { return }
        activate()
        speech.stopSpeaking(at: .immediate)
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "es-ES")
        speech.speak(utterance)
    }

    /// Al salir de la sesión: corta la voz y devuelve el audio a las demás apps.
    func stop() {
        speech.stopSpeaking(at: .immediate)
        releaseTask?.cancel()
        deactivate()
    }

    private func play(_ name: String) {
        guard let player = players[name] else { return }
        activate()
        player.currentTime = 0
        player.play()
        releaseSoon(after: player.duration + 0.3)
    }

    private func activate() {
        releaseTask?.cancel()
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private func releaseSoon(after seconds: Double) {
        releaseTask?.cancel()
        releaseTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard let self, !Task.isCancelled, !self.speech.isSpeaking else { return }
            self.deactivate()
        }
    }

    private func deactivate() {
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in self?.releaseSoon(after: 0.3) }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor [weak self] in self?.releaseSoon(after: 0.3) }
    }
}

/// Muestra el recordatorio también cuando Flexo está abierta.
final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }
}

enum Reminders {
    static let id = "flexo.daily"

    static func schedule(at time: ReminderTime) async -> Bool {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) == true else { return false }
        center.removePendingNotificationRequests(withIdentifiers: [id])
        let content = UNMutableNotificationContent()
        content.title = "Hora de estirar"
        content.body = "Unos minutos de Flexo para mantener tu racha."
        content.sound = .default
        let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: time.hour, minute: time.minute), repeats: true)
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        return true
    }

    static func cancel() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [id])
    }
}

/// Guarda cada sesión como un entrenamiento de flexibilidad en Salud.
final class HealthService: @unchecked Sendable {
    static let shared = HealthService()
    private let store = HKHealthStore()

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    func requestAccess() async -> Bool {
        guard isAvailable else { return false }
        do {
            try await store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: [])
            return store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized
        } catch { return false }
    }

    func saveFlexibilitySession(start: Date, seconds: Int) async {
        guard isAvailable, store.authorizationStatus(for: HKObjectType.workoutType()) == .sharingAuthorized else { return }
        let config = HKWorkoutConfiguration()
        config.activityType = .flexibility
        config.locationType = .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: .local())
        do {
            try await builder.beginCollection(at: start)
            try await builder.endCollection(at: start.addingTimeInterval(TimeInterval(seconds)))
            _ = try await builder.finishWorkout()
        } catch {
            // Salud es opcional: si falla, la sesión ya quedó en el historial de Flexo.
        }
    }
}
