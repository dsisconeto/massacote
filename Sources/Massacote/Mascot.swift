import AppKit
import AVFoundation
import SwiftUI

enum Mascot: String, Codable, CaseIterable, Identifiable {
    case dog, cat, gopher
    case vesper, brasa, vento, nucleo
    case lira, sol, brisa, iris
    case caio, luna, faia, pipo

    var id: Self { self }

    var title: String {
        switch self {
        case .dog: "Cachorro"
        case .cat: "Gato"
        case .gopher: "Gopher"
        case .vesper: "Vésper"
        case .brasa: "Brasa"
        case .vento: "Vento"
        case .nucleo: "Núcleo"
        case .lira: "Lira"
        case .sol: "Sol"
        case .brisa: "Brisa"
        case .iris: "Íris"
        case .caio: "Caio"
        case .luna: "Luna"
        case .faia: "Faia"
        case .pipo: "Pipo"
        }
    }

    var symbol: String {
        switch self {
        case .dog: "dog.fill"
        case .cat: "cat.fill"
        default: "pawprint.fill"
        }
    }

    var voiceNames: [String] {
        let preferred = switch self {
        case .dog, .vesper: "Reed"
        case .cat, .lira: "Luciana"
        case .gopher, .brasa, .pipo: "Rocko"
        case .vento, .caio: "Eddy"
        case .nucleo: "Grandpa"
        case .sol, .luna: "Flo"
        case .brisa: "Sandy"
        case .iris: "Shelley"
        case .faia: "Grandma"
        }
        let alternatives = switch self {
        case .cat, .lira, .sol, .brisa, .iris, .luna, .faia:
            ["Luciana", "Sandy", "Flo", "Shelley", "Grandma"]
        default:
            ["Eddy", "Reed", "Rocko", "Grandpa"]
        }
        return [preferred] + alternatives.filter { $0 != preferred }
    }

    var systemVoice: AVSpeechSynthesisVoice? {
        let brazilian = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "pt-BR" }
        return voiceNames.lazy.compactMap { name in
            brazilian.filter { $0.name == name }.max { $0.quality.rawValue < $1.quality.rawValue }
        }.first ?? AVSpeechSynthesisVoice(language: "pt-BR")
    }

    fileprivate var fur: Color {
        switch self {
        case .dog: Color(red: 0.82, green: 0.47, blue: 0.26)
        case .cat: Color(red: 0.64, green: 0.59, blue: 0.87)
        case .gopher: Color(red: 0.24, green: 0.70, blue: 0.76)
        default: .clear
        }
    }
}

@MainActor
final class MascotPlayer: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    var mascot: Mascot?

    @Published private(set) var wordStarted = Date.distantPast
    @Published private(set) var wordDuration = 0.25
    private var speaking: ObjectIdentifier?
    private var panel: NSPanel?

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            speaking = id
            wordStarted = .distantPast
            updatePanel()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                     willSpeakRangeOfSpeechString characterRange: NSRange,
                                     utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        let duration = min(0.68, max(0.18, Double(characterRange.length) * 0.058))
        DispatchQueue.main.async { [weak self] in
            guard let self, speaking == id else { return }
            wordDuration = duration
            wordStarted = .now
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        endSpeech(ObjectIdentifier(utterance))
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        endSpeech(ObjectIdentifier(utterance))
    }

    private nonisolated func endSpeech(_ id: ObjectIdentifier) {
        DispatchQueue.main.async { [weak self] in
            guard let self, speaking == id else { return }
            speaking = nil
            updatePanel()
        }
    }

    private func updatePanel() {
        guard let mascot, speaking != nil else {
            panel?.orderOut(nil)
            panel = nil
            return
        }
        if let panel {
            panel.contentView = NSHostingView(rootView: FlyingMascot(mascot: mascot, player: self))
            return
        }
        let pointer = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) ?? NSScreen.main else { return }
        let area = screen.visibleFrame
        let size = FlyingMascot.size
        let panel = NSPanel(
            contentRect: NSRect(x: area.maxX - size.width - 24, y: area.minY + 24,
                                width: size.width, height: size.height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "Mascote falando"
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.contentView = NSHostingView(rootView: FlyingMascot(mascot: mascot, player: self))
        self.panel = panel
        panel.orderFrontRegardless()
    }
}

private struct FlyingMascot: View {
    static let size = CGSize(width: 220, height: 206)

    let mascot: Mascot
    @ObservedObject var player: MascotPlayer
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = Date.now

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            let elapsed = timeline.date.timeIntervalSince(appeared)
            let wordAge = timeline.date.timeIntervalSince(player.wordStarted)
            let mouth = (0..<player.wordDuration).contains(wordAge)
                ? abs(sin(wordAge * 24)) * (1 - 0.28 * wordAge / player.wordDuration) : 0
            let blink = elapsed.truncatingRemainder(dividingBy: 3.8) > 3.67
            Group {
                if let artwork = IllustratedMascot.artwork(for: mascot) {
                    artwork.view(openness: mouth)
                        .frame(width: 176, height: 176)
                } else {
                    Canvas { context, _ in
                        draw(in: context, mouth: mouth, blink: blink, flight: elapsed)
                    }
                    .frame(width: 148, height: 136)
                }
            }
            .rotationEffect(.degrees(reduceMotion ? 0 : sin(elapsed * 1.7) * 7 - 5))
            .offset(x: reduceMotion ? 0 : sin(elapsed * 1.25) * 15,
                    y: reduceMotion ? 0 : cos(elapsed * 2.4) * 10)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityHidden(true)
    }

    private func draw(in context: GraphicsContext, mouth: Double, blink: Bool, flight: Double) {
        let ink = Color(red: 0.15, green: 0.13, blue: 0.22)
        let cream = Color(red: 1, green: 0.91, blue: 0.81)
        let fur = mascot.fur
        let darkFur = fur.mix(with: ink, by: 0.28)

        func ellipse(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: x, y: y, width: width, height: height))
        }

        func fill(_ shape: Path, _ color: Color, outline: Bool = false) {
            context.fill(shape, with: .color(color))
            if outline { context.stroke(shape, with: .color(ink), lineWidth: 2.5) }
        }

        func ear(_ x: CGFloat, direction: CGFloat) {
            let shape = Path { path in
                path.move(to: CGPoint(x: x, y: 49))
                switch mascot {
                case .dog:
                    path.addQuadCurve(to: CGPoint(x: x + 23 * direction, y: 66),
                                      control: CGPoint(x: x + 26 * direction, y: 36))
                    path.addQuadCurve(to: CGPoint(x: x + 6 * direction, y: 82),
                                      control: CGPoint(x: x + 24 * direction, y: 91))
                case .cat:
                    path.addQuadCurve(to: CGPoint(x: x + 12 * direction, y: 23),
                                      control: CGPoint(x: x + 8 * direction, y: 16))
                    path.addQuadCurve(to: CGPoint(x: x + 20 * direction, y: 53),
                                      control: CGPoint(x: x + 20 * direction, y: 31))
                    path.addLine(to: CGPoint(x: x - 5 * direction, y: 59))
                case .gopher:
                    path.addQuadCurve(to: CGPoint(x: x + 15 * direction, y: 32),
                                      control: CGPoint(x: x - 7 * direction, y: 25))
                    path.addQuadCurve(to: CGPoint(x: x + 17 * direction, y: 58),
                                      control: CGPoint(x: x + 30 * direction, y: 53))
                    path.addLine(to: CGPoint(x: x - 5 * direction, y: 61))
                default: break
                }
                path.closeSubpath()
            }
            fill(shape, darkFur, outline: true)
            if mascot != .dog {
                let innerX = x + (direction < 0 ? -15 : 5)
                fill(ellipse(innerX, mascot == .cat ? 35 : 38, 10, 14), .pink.opacity(0.68))
            }
        }

        let thrust = reduceMotion ? 0 : abs(sin(flight * 12)) * 8
        for x in [42.0, 88.0] {
            fill(ellipse(x + 3, 101, 6, 15 + thrust), .orange.opacity(0.66))
            fill(ellipse(x + 4, 102, 4, 8 + thrust / 2), .yellow)
            fill(Path(roundedRect: CGRect(x: x, y: 80, width: 12, height: 26),
                      cornerRadius: 5), Color(red: 0.81, green: 0.76, blue: 0.99), outline: true)
        }
        fill(ellipse(53, 77, 41, 31), darkFur, outline: true)
        fill(ellipse(61, 88, 25, 15), cream)
        fill(ellipse(53, 98, 15, 12), fur, outline: true)
        fill(ellipse(80, 98, 15, 12), fur, outline: true)

        ear(48, direction: -1)
        ear(100, direction: 1)
        fill(ellipse(39, 38, 70, 54), fur, outline: true)
        fill(ellipse(55, 62, 38, 26), cream)
        for x in [51.0, 90.0] {
            fill(ellipse(x, 66, 8, 5), .pink.opacity(0.72))
        }
        for x in [55.0, 87.0] {
            fill(ellipse(x, blink ? 59 : 55, 6, blink ? 2 : 10), ink)
            if !blink { fill(ellipse(x + 1, 56, 2, 2), .white) }
        }
        fill(ellipse(70, 64, 8, 5), ink)
        fill(ellipse(68 - mouth * 2, 73, 12 + mouth * 4, 2 + mouth * 11), ink)
        if mouth > 0.4 {
            fill(ellipse(71, 74 + mouth * 7, 6, 3), .pink)
        }
        if mascot == .gopher {
            fill(Path(roundedRect: CGRect(x: 72, y: 73, width: 4, height: 4), cornerRadius: 1), .white)
        }
    }
}
