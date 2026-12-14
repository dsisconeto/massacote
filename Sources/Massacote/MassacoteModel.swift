import AppKit
import AVFoundation
import SwiftUI
import UserNotifications

enum NotificationPermission {
    case unknown, ready, denied, unrequested

    init(_ status: UNAuthorizationStatus) {
        switch status {
        case .authorized, .provisional, .ephemeral: self = .ready
        case .denied: self = .denied
        case .notDetermined: self = .unrequested
        @unknown default: self = .unknown
        }
    }
}

private final class ForegroundNotifications: NSObject, UNUserNotificationCenterDelegate {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }
}

@MainActor
final class MassacoteModel: ObservableObject {
    @Published var preferences: Preferences {
        didSet {
            if let data = try? JSONEncoder().encode(preferences) {
                UserDefaults.standard.set(data, forKey: Self.preferencesKey)
            }
        }
    }
    @Published private(set) var permission: NotificationPermission = .unknown
    @Published private(set) var history: [ReceivedEvent]
    @Published private(set) var playbackError: String?

    var lastDelivery: Delivery? { history.first?.delivery }

    private static let preferencesKey = "eventPreferences"
    private let center = UNUserNotificationCenter.current()
    private let notificationDelegate = ForegroundNotifications()
    private let speech = AVSpeechSynthesizer()
    private let mascotPlayer = MascotPlayer()
    private var testPlayer: AVAudioPlayer?
    private var audioPlayer: AVAudioPlayer?
    private var audioQueue: [AudioRequest] = []
    private var queueTask: Task<Void, Never>?
    private var audioTask: Task<Void, Never>?
    private var requestingPermission = false
    private var recordedEventIDs: Set<UUID>

    private struct AudioRequest {
        let tone: Tone?
        let speechText: String?
        var previewSpeech: SpeechProfile?
    }

    private struct SpeechProfile {
        let mascot: Mascot?
        let voice: AVSpeechSynthesisVoice?
    }

    private func speechProfile(for mascot: Mascot?) -> SpeechProfile {
        let voice = (mascot ?? .dog).systemVoice
        return SpeechProfile(mascot: mascot, voice: voice)
    }

    var mascotVoiceName: String {
        speechProfile(for: preferences.mascot).voice?.name ?? "Nenhuma voz disponível"
    }

    init() {
        let data = UserDefaults.standard.data(forKey: Self.preferencesKey)
        preferences = data.flatMap { try? JSONDecoder().decode(Preferences.self, from: $0) } ?? Preferences()
        let entries = ReceivedHistory.load()
        history = entries
        recordedEventIDs = Set(entries.map(\.id))
        speech.delegate = mascotPlayer
    }

    func start() {
        guard preferences.mascot != nil, queueTask == nil else { return }
        center.delegate = notificationDelegate
        queueTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.receivePendingDeliveries()
                try? await Task.sleep(for: .milliseconds(450))
            }
        }
        Task { await refreshPermission() }
    }

    func receivePendingDeliveries() {
        for delivery in LocalQueue.drain(recording: recordReceivedEvent) {
            deliver(delivery)
        }
    }

    private func recordReceivedEvent(_ delivery: Delivery) throws {
        guard !recordedEventIDs.contains(delivery.id) else { return }
        let entry = ReceivedEvent(receivedAt: .now, delivery: delivery)
        try ReceivedHistory.save(entry)
        recordedEventIDs.insert(delivery.id)
        history.insert(entry, at: 0)
    }

    func refreshPermission() async {
        permission = NotificationPermission(await center.notificationSettings().authorizationStatus)
    }

    func requestPermission() async {
        guard !requestingPermission else { return }
        requestingPermission = true
        defer { requestingPermission = false }

        await refreshPermission()
        guard permission == .unrequested else { return }

        do {
            _ = try await center.requestAuthorization(options: [.alert])
        } catch {
            playbackError = "Não foi possível solicitar permissão para notificações."
        }
        await refreshPermission()
    }

    func openNotificationSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }

    func playSample(_ tone: Tone) {
        do {
            testPlayer = try player(for: tone)
            if testPlayer?.play() != true { playbackError = "Não foi possível tocar “\(tone.title)”." }
        } catch {
            playbackError = "Não foi possível carregar “\(tone.title)”."
        }
    }

    func previewVoice(for mascot: Mascot? = nil) {
        let profile = speechProfile(for: mascot ?? preferences.mascot)
        let message = profile.mascot.map { "Olá! Eu sou \($0.title). Este é um aviso do Massacote." }
            ?? "Olá! Esta é a voz dos avisos do Massacote."
        audioQueue.append(AudioRequest(tone: nil, speechText: message, previewSpeech: profile))
        startAudioQueue()
    }

    func test(_ event: Event) {
        deliver(Delivery(id: UUID(), event: event, message: event.sample,
                         title: "Teste · \(event.title)", channels: nil))
    }

    func dismissError() { playbackError = nil }

    private func deliver(_ delivery: Delivery) {
        let profile = preferences[delivery.event]
        let channels = delivery.channels ?? profile.channels

        if channels.contains(.notification) {
            Task { await notify(delivery) }
        }
        if channels.contains(.sound) || channels.contains(.speech) {
            audioQueue.append(AudioRequest(
                tone: channels.contains(.sound) ? profile.tone : nil,
                speechText: channels.contains(.speech) ? delivery.message ?? delivery.event.title : nil
            ))
            startAudioQueue()
        }
    }

    private func notify(_ delivery: Delivery) async {
        await refreshPermission()
        guard permission == .ready else { return }
        let content = UNMutableNotificationContent()
        content.title = delivery.title ?? delivery.event.title
        content.body = delivery.message ?? ""
        do {
            try await center.add(UNNotificationRequest(
                identifier: delivery.id.uuidString, content: content, trigger: nil
            ))
        } catch {
            playbackError = "Não foi possível enviar a notificação."
        }
    }

    private func startAudioQueue() {
        guard audioTask == nil else { return }
        audioTask = Task {
            while !audioQueue.isEmpty {
                let request = audioQueue.removeFirst()
                if let tone = request.tone {
                    await play(tone)
                }
                if let text = request.speechText {
                    let profile = request.previewSpeech ?? speechProfile(for: preferences.mascot)
                    guard let voice = profile.voice else {
                        playbackError = "Nenhuma das vozes do Massacote está disponível em português do Brasil."
                        continue
                    }
                    let utterance = AVSpeechUtterance(string: text)
                    utterance.voice = voice
                    mascotPlayer.mascot = profile.mascot
                    speech.speak(utterance)
                    while speech.isSpeaking {
                        try? await Task.sleep(for: .milliseconds(100))
                    }
                }
            }
            audioTask = nil
        }
    }

    private func player(for tone: Tone) throws -> AVAudioPlayer {
        guard let url = Bundle.main.url(forResource: tone.rawValue, withExtension: "wav", subdirectory: "Tones") else {
            throw CocoaError(.fileNoSuchFile)
        }
        let player = try AVAudioPlayer(contentsOf: url)
        player.volume = Float(preferences.soundVolume)
        return player
    }

    private func play(_ tone: Tone) async {
        do {
            let player = try player(for: tone)
            audioPlayer = player
            if player.play() {
                try? await Task.sleep(for: .seconds(player.duration))
            } else {
                playbackError = "Não foi possível tocar “\(tone.title)”."
            }
            audioPlayer = nil
        } catch {
            playbackError = "Não foi possível carregar “\(tone.title)”."
        }
    }
}
