import Foundation

enum Event: String, CaseIterable, Codable, Identifiable {
    case completed = "concluido"
    case error = "erro"
    case blocked = "bloqueado"
    case warning = "atencao"
    case alert = "alerta"
    case notice = "aviso"

    var id: Self { self }

    var title: String {
        switch self {
        case .completed: "Tarefa concluída"
        case .error: "Erro"
        case .blocked: "Bloqueio"
        case .warning: "Atenção"
        case .alert: "Alerta urgente"
        case .notice: "Aviso"
        }
    }

    var detail: String {
        switch self {
        case .completed: "Quando o Codex termina uma tarefa."
        case .error: "Quando uma execução falha."
        case .blocked: "Quando o Codex precisa de você para continuar."
        case .warning: "Quando vale prestar atenção e o trabalho pode seguir."
        case .alert: "Quando algo precisa da sua atenção agora."
        case .notice: "Quando o Codex tem uma atualização para você."
        }
    }

    var sample: String {
        switch self {
        case .completed: "Terminei a tarefa. Tudo pronto para sua revisão."
        case .error: "A execução falhou. O teste encontrou um erro."
        case .blocked: "Preciso da sua confirmação para continuar."
        case .warning: "Atenção. Encontrei algo que vale revisar."
        case .alert: "Alerta urgente. Preciso que você verifique a execução agora."
        case .notice: "Tenho uma atualização sobre a tarefa."
        }
    }

    var defaults: Profile {
        switch self {
        case .completed: Profile(channels: [.sound, .speech], tone: .orbit)
        case .error: Profile(channels: [.sound, .notification], tone: .fracture)
        case .blocked: Profile(channels: [.sound, .speech, .notification], tone: .beacon)
        case .warning: Profile(channels: [.sound, .notification], tone: .signal)
        case .alert: Profile(channels: [.sound, .speech, .notification], tone: .pulse)
        case .notice: Profile(channels: [.speech, .notification], tone: .ripple)
        }
    }
}

enum Channel: String, CaseIterable, Codable {
    case sound = "som"
    case speech = "fala"
    case notification = "notificacao"
}

enum Tone: String, CaseIterable, Codable, Identifiable {
    case orbit, fracture, beacon, signal, pulse, ripple, drift

    var id: Self { self }

    var title: String {
        switch self {
        case .orbit: "Órbita"
        case .fracture: "Fratura"
        case .beacon: "Farol"
        case .signal: "Sinal"
        case .pulse: "Pulso"
        case .ripple: "Onda"
        case .drift: "Brisa"
        }
    }
}

struct Profile: Codable {
    var channels: Set<Channel>
    var tone: Tone
}

struct Preferences: Codable {
    var profiles: [Event: Profile] = [:]
    var voiceIdentifier: String?
    var soundVolume = 0.75

    subscript(event: Event) -> Profile {
        get { profiles[event] ?? event.defaults }
        set { profiles[event] = newValue }
    }
}

struct Delivery: Codable {
    let id: UUID
    let event: Event
    let message: String?
    let title: String?
    let channels: Set<Channel>?
}
